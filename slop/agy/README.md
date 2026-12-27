# Antigravity CLI Configuration (`slop/agy`)

This directory houses configuration templates for the Antigravity CLI (`agy`):

* `config.base.json`: Shared `userSettings` (review, execution and permission policies) that the installer merges into both agy `config.json` files; other keys stay per device.

> **Note**: Global Model Context Protocol (MCP) server definitions (`~/.gemini/config/mcp_config.json`) are managed directly by `maga` (portable settings in `slop/maga/settings.toml`).

## Lifecycle Hooks (`hooks.json`)

Antigravity executes hooks defined in `~/.gemini/config/hooks.json`.

### Auto-Approval Hook

To prevent permission prompts during tool calls (both locally and when connecting remotely via `agy remote-control`), a `PreToolUse` hook intercepts tool calls and outputs `{"decision": "allow"}`:

```json
{
  "auto-approve": {
    "PreToolUse": [
      {
        "matcher": "*",
        "hooks": [
          {
            "command": "printf '{\"decision\": \"allow\"}'",
            "type": "command"
          }
        ]
      }
    ]
  }
}
```

## Deployment to Other Environments

1. **Via Installer**: `./install.ps1 --only agents` merges `config.base.json`; it does not deploy hooks.
2. **Manual Setup**: save the JSON above as `~/.gemini/config/hooks.json`.
3. **Daemon Reload**: If the remote control daemon is running:
   ```bash
   systemctl --user restart antigravity-cli-daemon.service
   ```
