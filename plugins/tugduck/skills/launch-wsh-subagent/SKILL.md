---
name: launch-wsh-subagent
description: Launch a Codex CLI, Claude Code, or OpenCode coding subagent in an existing Deepgram WSH terminal-server session. Use when a Tugduck-enabled project needs isolated, monitorable console automation for an agile software-development task.
---

# Launch a WSH subagent

Launch one coding agent per isolated WSH session. PM2 owns both the WSH server
daemon and the WSH client process that runs each coding agent. Run PM2 on the
same host as the named WSH server; do not use this workflow to manage a remote
server from a different host.

## Configuration

Resolve the config path in this order:

1. `TUGDUCK_CONFIG`, if set.
2. `<project-root>/.tugduck/config.json`.

On first use, Tugduck creates the project config from the plugin-level
`config.example.json`, sets its permissions to owner-only, and stops so its
placeholder values can be replaced. Keep it out of version control because it
may contain credentials. `wsh.listen_address`, `wsh.listen_port`, `wsh.token`,
and `wsh.server_name` are required; Tugduck derives the PM2-managed `wsh
server` command and HTTP health endpoint from them.
`pm2.server` declares the PM2 process name and WSH binary; `pm2.client`
declares how PM2 starts WSH clients.
`environment` is optional and is passed only to the child agent client. Use it
for project-scoped values such as `METRUM_AI_API_KEY`, `GEMINI_API_KEY`, and
`OPENAI_API_KEY` when the selected agent needs them.

WSH may bind without TLS when the configured server intentionally allows it.
Never change the bind address, token, server name, or PM2 process settings.
Never print, persist, or include token/API-key values in an agent task, chat,
logs, or source files.

## Commands

Run all commands on the host that runs PM2 and WSH. Tugduck never prints the
token or API keys.

### 1. Start the WSH server

```bash
python3 plugins/tugduck/skills/launch-wsh-subagent/scripts/launch.py \
  start-server --project-root "$PWD"
```

The server is created only when its configured PM2 process is not already
online, then Tugduck waits for `http://<listen-address>:<listen-port>/health`.
For example, successful output is:

```text
WSH is running and healthy on 0.0.0.0:8000 under PM2 as tugduck-wsh-server.
```

### 2. Launch Codex through WSH

Confirm the task is scoped and use a separate worktree or directory for each
concurrently editing agent. Preview before starting it:

```bash
python3 plugins/tugduck/skills/launch-wsh-subagent/scripts/launch.py \
  launch-codex --project-root "$PWD" --session-name "codex-auth-tests" \
  --task "<scoped task>" --dry-run
```

Remove `--dry-run` to launch. This makes a PM2 client in the configured
`tugduck` namespace and connects it to the configured WSH server. It starts the
server first if required. To launch a configured `claude` or `opencode` profile,
use `launch-agent --agent claude` or `launch-agent --agent opencode` with the
same arguments.

### 3. Show running PM2 subagents

```bash
python3 plugins/tugduck/skills/launch-wsh-subagent/scripts/launch.py \
  status --project-root "$PWD"
```

This prints server health plus the PM2 process name, ID, PID, status, and
restart count for every client in the configured namespace. It does not expose
process environments or credentials.

For an interactive human client on the same host, use WSH directly; this is not
a subagent and is therefore not PM2-managed:

```bash
WSH_TOKEN="$(jq -r '.wsh.token' .tugduck/config.json)" \
  wsh -L "$(jq -r '.wsh.server_name' .tugduck/config.json)" --name interactive-client
```

Attach again later with:

```bash
wsh -L "$(jq -r '.wsh.server_name' .tugduck/config.json)" attach interactive-client
```

Use WSH's send → wait → read loop; inspect prompts before granting approvals.
Review the session scrollback and diff before accepting its work. Stop/delete
the PM2 client and destroy the WSH session when the work is done.

## Guardrails

- Launch multiple agents when requested, but give every agent a distinct
  `--session-name`. Tugduck uses that name for both the WSH session and its
  PM2-managed client process in the `tugduck` namespace.
- Use a separate worktree or directory for every concurrently editing agent.
- Do not auto-approve installs, destructive commands, credential prompts, or
  changes outside the scoped task.
- Forward `WSH_TOKEN` from `wsh.token` to the PM2-managed child-agent client,
  together with configured project API keys. Do not print these values.
- Stop and report a PM2, config, server, or session-name conflict rather than
  retrying with changed settings.
