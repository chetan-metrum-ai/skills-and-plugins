# skills-and-plugins

Public marketplace of reusable plugins for Codex and Claude Code. Each plugin
owns its skills and supporting files; there are no generated agent adapters or
separate canonical-skill copies.

## Install

### Codex CLI

```bash
codex plugin marketplace add chetan-metrum-ai/skills-and-plugins
codex plugin add banano@skills-and-plugins
```

Codex plugins are declared in `.agents/plugins/marketplace.json` and include a
`.codex-plugin/plugin.json` manifest.

### Claude Code

```text
/plugin marketplace add chetan-metrum-ai/skills-and-plugins
/plugin install banano@skills-and-plugins
```

Claude Code plugins are declared in `.claude-plugin/marketplace.json` and
include a `.claude-plugin/plugin.json` manifest.

### Tugduck in a project

Install Tugduck from this marketplace in Codex CLI or Claude Code as above. For
OpenCode, copy or link `plugins/tugduck/skills/launch-wsh-subagent` into the
project at `.opencode/skills/launch-wsh-subagent`; OpenCode automatically
discovers project skills in that directory.

Configure the WSH connection and any child-agent environment values in
`<project-root>/.tugduck/config.json` (or set `TUGDUCK_CONFIG`). Start from
Tugduck's plugin-level `config.example.json`, keep real tokens/API keys out of Git,
and configure PM2 to supervise the WSH daemon and each WSH client subagent.
Tugduck derives the plain `http://` health endpoint from the configured WSH
listen address and port; no separate URL is needed.

## Distribution archives

Create a ZIP for every plugin:

```bash
make all
# or: make dist
```

Archives are written to `dist/<plugin-name>.zip`. Each archive contains the
complete plugin directory, including both Codex and Claude Code manifests.

Banano resolves a missing `GEMINI_API_KEY` from project `env.json` (see
`env.json.example`). Keep real `env.json` files out of Git;
this repository already gitignores them.

## Plugins

- `banano` — Generate and edit Nano Banana Pro images with Gemini.
- `nvidia-setup` — Install or repair NVIDIA drivers, CUDA, Fabric Manager, and Docker GPU support on Ubuntu.
- `tugduck` — Launch PM2-managed agile subagents. On first use in a project, it creates `<that-project>/.tugduck/config.json` for WSH, PM2, agent, and API-key settings; `TUGDUCK_CONFIG` can override this location.

## Retired plugins

- `narrated-video-production` — use HeyGen's open-source
  [HyperFrames](https://github.com/heygen-com/hyperframes) skills
  (`npx skills add heygen-com/hyperframes`).

## Repository layout

```text
.agents/plugins/marketplace.json     Codex marketplace manifest
.claude-plugin/marketplace.json      Claude Code marketplace manifest
plugins/
  <plugin-name>/
    .codex-plugin/plugin.json         Codex plugin manifest
    .claude-plugin/plugin.json        Claude Code plugin manifest
    skills/<skill-name>/               Plugin-owned skill and bundled files
```

To add a plugin, place its skill and assets under `plugins/<plugin-name>/skills/`,
add both host manifests, and add it to both marketplace files. Validate the
Codex manifest with the plugin validator in your Codex installation, for example:

```bash
python3 ~/.codex/skills/.system/plugin-creator/scripts/validate_plugin.py plugins/<plugin-name>
```
