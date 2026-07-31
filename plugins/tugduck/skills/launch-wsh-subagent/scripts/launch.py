#!/usr/bin/env python3
"""Manage a PM2-supervised WSH server and coding-agent clients."""

from __future__ import annotations

import argparse
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any


SESSION_NAME = re.compile(r"^[A-Za-z0-9._-]{1,64}$")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)

    def project_command(name: str, help_text: str) -> argparse.ArgumentParser:
        command = commands.add_parser(name, help=help_text)
        command.add_argument("--project-root", required=True)
        command.add_argument("--dry-run", action="store_true")
        return command

    project_command("start-server", "start the configured WSH server under PM2")
    launch = project_command("launch-agent", "launch a configured coding agent through WSH under PM2")
    launch.add_argument("--agent", required=True)
    launch.add_argument("--task", required=True)
    launch.add_argument("--session-name")
    codex = project_command("launch-codex", "launch the configured Codex CLI profile through WSH under PM2")
    codex.add_argument("--task", required=True)
    codex.add_argument("--session-name")
    project_command("status", "show WSH health and PM2-managed subagents without secrets")
    return parser.parse_args()


def config_path(project_root: Path) -> Path:
    if value := os.environ.get("TUGDUCK_CONFIG"):
        return Path(value).expanduser()
    return project_root / ".tugduck" / "config.json"


def bootstrap_config(path: Path) -> bool:
    if path.is_file():
        return False
    if os.environ.get("TUGDUCK_CONFIG"):
        raise ValueError(f"TUGDUCK_CONFIG points to a missing config: {path}")
    template = Path(__file__).resolve().parents[3] / "config.example.json"
    if not template.is_file():
        raise RuntimeError("Tugduck plugin template is missing: config.example.json")
    path.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(template, path)
    path.chmod(0o600)
    return True


def load_config(path: Path) -> dict[str, Any]:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError as exc:
        raise ValueError(f"Tugduck config not found: {path}") from exc
    except json.JSONDecodeError as exc:
        raise ValueError(f"Tugduck config is not valid JSON: {path}") from exc
    if not isinstance(value, dict):
        raise ValueError("Tugduck config must contain an object")
    return value


def require_object(value: dict[str, Any], key: str) -> dict[str, Any]:
    result = value.get(key)
    if not isinstance(result, dict):
        raise ValueError(f"config.{key} must be an object")
    return result


def require_string(value: dict[str, Any], key: str) -> str:
    result = value.get(key)
    if not isinstance(result, str) or not result.strip():
        raise ValueError(f"config.{key} must be a non-empty string")
    return result


def string_list(value: Any, field: str) -> list[str]:
    if not isinstance(value, list) or not all(isinstance(item, str) for item in value):
        raise ValueError(f"{field} must be an array of strings")
    return value


def string_map(value: Any, field: str) -> dict[str, str]:
    if not isinstance(value, dict) or not all(isinstance(key, str) and isinstance(item, str) for key, item in value.items()):
        raise ValueError(f"{field} must be an object of string values")
    return value


def pm2_processes() -> list[dict[str, Any]]:
    completed = subprocess.run(["pm2", "jlist"], text=True, capture_output=True, check=False)
    if completed.returncode != 0:
        raise RuntimeError(f"pm2 jlist failed: {completed.stderr.strip()}")
    try:
        # PM2 may prepend its first-run banner before the JSON process list.
        value = json.loads(completed.stdout[completed.stdout.find("["):])
    except json.JSONDecodeError as exc:
        raise RuntimeError("pm2 jlist did not return JSON") from exc
    return value if isinstance(value, list) else []


def pm2_start(command: str, name: str, cwd: str, args: list[str], env: dict[str, str], *, namespace: str | None = None, autorestart: bool) -> None:
    invocation = ["pm2", "start", command, "--name", name, "--cwd", cwd, "--interpreter", "none"]
    if namespace:
        invocation.extend(["--namespace", namespace])
    if not autorestart:
        invocation.append("--no-autorestart")
    invocation.extend(["--", *args])
    completed = subprocess.run(invocation, env={**os.environ, **env}, text=True, capture_output=True, check=False)
    if completed.returncode != 0:
        raise RuntimeError(f"pm2 start {name} failed: {completed.stderr.strip() or completed.stdout.strip()}")


def wait_for_wsh(base_url: str, timeout_seconds: int) -> None:
    deadline = time.monotonic() + timeout_seconds
    while time.monotonic() < deadline:
        try:
            with urllib.request.urlopen(f"{base_url.rstrip('/')}/health", timeout=2) as response:
                if response.status == 200:
                    return
        except urllib.error.URLError:
            time.sleep(0.5)
    raise RuntimeError("PM2 started the WSH process, but its configured health endpoint did not become ready")


def wsh_healthy(base_url: str) -> bool:
    try:
        with urllib.request.urlopen(f"{base_url.rstrip('/')}/health", timeout=2) as response:
            return response.status == 200
    except urllib.error.URLError:
        return False


def process_state(process: dict[str, Any]) -> dict[str, Any]:
    environment = process.get("pm2_env")
    environment = environment if isinstance(environment, dict) else {}
    return {
        "name": process.get("name"),
        "pm_id": process.get("pm_id"),
        "pid": environment.get("pid"),
        "status": environment.get("status"),
        "restarts": environment.get("restart_time"),
    }


def start_server(*, processes: list[dict[str, Any]], server_process: str, server_command: str, project_root: str, server_args: list[str], server_env: dict[str, str], base_url: str, dry_run: bool) -> None:
    already_running = any(process.get("name") == server_process and isinstance(process.get("pm2_env"), dict) and process["pm2_env"].get("status") == "online" for process in processes)
    if dry_run:
        print(json.dumps({"server": {"pm2_name": server_process, "already_online": already_running, "command": server_command, "args": server_args, "env": {key: "[redacted]" for key in server_env}}}, indent=2))
        return
    if not already_running:
        pm2_start(server_command, server_process, project_root, server_args, server_env, autorestart=True)
    wait_for_wsh(base_url, 15)
    print(f"WSH is running and healthy on {base_url.removeprefix('http://')} under PM2 as {server_process}.")


def show_status(*, processes: list[dict[str, Any]], server_process: str, client_namespace: str, base_url: str, listen_address: str, listen_port: str, server_name: str, config_file: Path) -> None:
    server = next((process for process in processes if process.get("name") == server_process), None)
    clients = [process_state(process) for process in processes if isinstance(process.get("pm2_env"), dict) and process["pm2_env"].get("namespace") == client_namespace]
    server_state = process_state(server) if server else None
    healthy = wsh_healthy(base_url)
    print(json.dumps({
        "config": str(config_file),
        "wsh": {
            "server_name": server_name,
            "listen_address": listen_address,
            "listen_port": listen_port,
            "healthy": healthy,
            "pm2_process": server_state,
        },
        "subagents": clients,
    }, indent=2))


def main() -> None:
    args = parse_args()
    config_file = config_path(Path(args.project_root).resolve())
    if bootstrap_config(config_file):
        print(f"Created {config_file}. Set its placeholder values and rerun Tugduck.")
        return
    config = load_config(config_file)
    wsh = require_object(config, "wsh")
    listen_address = require_string(wsh, "listen_address")
    listen_port = require_string(wsh, "listen_port")
    token = require_string(wsh, "token")
    base_url = f"http://{listen_address}:{listen_port}"
    server_name = require_string(wsh, "server_name")
    project_root = require_string(config, "project_root")
    pm2 = require_object(config, "pm2")
    server = require_object(pm2, "server")
    client = require_object(pm2, "client")
    server_process = require_string(server, "name")
    server_command = require_string(server, "command")
    server_args = ["server", "--bind", f"{listen_address}:{listen_port}", "--server-name", server_name]
    server_env = {"WSH_TOKEN": token}
    client_namespace = require_string(client, "namespace")
    processes = pm2_processes()
    if args.command == "start-server":
        start_server(processes=processes, server_process=server_process, server_command=server_command, project_root=project_root, server_args=server_args, server_env=server_env, base_url=base_url, dry_run=args.dry_run)
        return
    if args.command == "status":
        show_status(processes=processes, server_process=server_process, client_namespace=client_namespace, base_url=base_url, listen_address=listen_address, listen_port=listen_port, server_name=server_name, config_file=config_file)
        return

    agent_name = "codex" if args.command == "launch-codex" else args.agent
    agents = require_object(config, "agents")
    profile = agents.get(agent_name)
    if not isinstance(profile, dict):
        raise ValueError(f"agent profile not found: {agent_name}")
    agent_command = require_string(profile, "command")
    agent_args = string_list(profile.get("args", []), f"config.agents.{agent_name}.args")
    client_command = require_string(client, "command")
    client_prefix = require_string(client, "name_prefix")
    session_name = args.session_name or f"{client_prefix}-{agent_name}"
    if not SESSION_NAME.fullmatch(session_name):
        raise ValueError("session name must be 1-64 letters, digits, dots, hyphens, or underscores")
    environment = string_map(config.get("environment", {}), "config.environment")
    client_env = {**environment, "WSH_TOKEN": token}
    agent_launch = shlex.join([agent_command, *agent_args, args.task])
    client_args = ["-L", server_name, "--name", session_name, "-c", agent_launch]
    if args.dry_run:
        print(json.dumps({"subagent_client": {"pm2_name": session_name, "namespace": client_namespace, "command": client_command, "args": client_args, "env": {key: "[redacted]" for key in client_env}}}, indent=2))
        return
    start_server(processes=processes, server_process=server_process, server_command=server_command, project_root=project_root, server_args=server_args, server_env=server_env, base_url=base_url, dry_run=False)
    pm2_start(client_command, session_name, project_root, client_args, client_env, namespace=client_namespace, autorestart=False)
    print(json.dumps({"subagent_process": session_name, "session": session_name, "agent": agent_name}, indent=2))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, RuntimeError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        raise SystemExit(1)
