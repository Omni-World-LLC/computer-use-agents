# Agent setup runbook

Use this file when an agent is asked to install or repair this repo and the local CUA setup.

The goal is a CLI-first CUA installation that any agent can use through global commands:

```bash
cua-driver
cua
```

## 0. Preconditions

Target platform for host CUA Driver is macOS.

Required commands:

```bash
command -v git
command -v curl
command -v python3
command -v tar
```

Helpful commands:

```bash
command -v gh || true
command -v shasum || true
command -v codesign || true
command -v spctl || true
```

Do not continue silently if the machine is not macOS:

```bash
test "$(uname -s)" = "Darwin"
```

## 1. Clone or enter the repo

Default path on Kamell's machine:

```bash
mkdir -p /Users/kamell/Documents/Projects/labs
cd /Users/kamell/Documents/Projects/labs
```

If the repo does not exist:

```bash
git clone https://github.com/Omni-World-LLC/computer-use-agents.git cua
cd cua
```

If it already exists:

```bash
cd /Users/kamell/Documents/Projects/labs/cua
```

Normalize remotes:

```bash
git remote set-url origin https://github.com/Omni-World-LLC/computer-use-agents.git 2>/dev/null || git remote add origin https://github.com/Omni-World-LLC/computer-use-agents.git
git remote set-url cua https://github.com/trycua/cua.git 2>/dev/null || git remote add cua https://github.com/trycua/cua.git
git branch -M main
```

Update local main when safe:

```bash
git fetch origin
git status --short --branch
```

If there are local changes, stop and report them. Do not overwrite them.

If clean:

```bash
git pull --ff-only origin main
```

## 2. Install Cua Driver.app

Use the official signed release installer:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/trycua/cua/main/libs/cua-driver/scripts/install.sh)"
```

Pin a release if needed:

```bash
CUA_DRIVER_VERSION=0.1.2 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/trycua/cua/main/libs/cua-driver/scripts/install.sh)"
```

Start the daemon:

```bash
open -n -g -a CuaDriver --args serve
```

Grant macOS permissions when prompted:

- Accessibility
- Screen Recording

The user may need to approve these manually in System Settings.

## 3. Install global CLI commands

The official installer usually creates `/usr/local/bin/cua-driver`. This repo prefers Homebrew's global path when available.

```bash
if [ -d /opt/homebrew/bin ] && [ -w /opt/homebrew/bin ]; then
  ln -sf /Applications/CuaDriver.app/Contents/MacOS/cua-driver /opt/homebrew/bin/cua-driver
fi
```

Install the agent helper as `cua`:

```bash
mkdir -p "$HOME/.local/bin"
cp libs/cua-driver/scripts/agent-cli-helper.sh "$HOME/.local/bin/cua"
chmod +x "$HOME/.local/bin/cua"

if [ -d /opt/homebrew/bin ] && [ -w /opt/homebrew/bin ]; then
  ln -sf "$HOME/.local/bin/cua" /opt/homebrew/bin/cua
else
  printf 'Add %s to PATH or symlink %s manually.\n' "$HOME/.local/bin" "$HOME/.local/bin/cua"
fi
```

Verify PATH:

```bash
command -v cua-driver
command -v cua
```

If `cua-driver` is missing but `/usr/local/bin/cua-driver` exists, either use that path or add `/usr/local/bin` to PATH.

## 4. Configure fast automation defaults

```bash
cua fast
```

Equivalent raw commands:

```bash
cua-driver call set_agent_cursor_enabled '{"enabled":false}'
cua-driver call set_agent_cursor_motion '{"glide_duration_ms":50,"dwell_after_click_ms":0,"idle_hide_ms":1000}'
cua-driver config set capture_mode ax
```

Use `cua demo` only when the user wants visible cursor movement.

## 5. Verify the install

Run all commands below before reporting success.

```bash
cua-driver --version
cua status
cua-driver call get_screen_size '{}'
cua-driver call list_apps '{}'
```

Launch Calculator:

```bash
cua calc
```

Find the Calculator PID from `list_apps` if needed:

```bash
cua-driver call list_apps '{}'
```

Then list windows:

```bash
cua windows <calculator_pid>
```

Read window state:

```bash
cua state <calculator_pid> <window_id>
```

Capture a screenshot:

```bash
cua screenshot <window_id> /tmp/cua-calculator.png
test -s /tmp/cua-calculator.png
```

A healthy final state has:

- `cua-driver --version` prints the installed version.
- `cua status` completes.
- `get_screen_size` returns display dimensions.
- Calculator launches.
- `cua windows` finds a Calculator window.
- `cua state` returns an AX tree.
- `/tmp/cua-calculator.png` exists and is not empty.

## 6. Optional MCP setup

CLI is the default control plane. MCP is optional for clients that require it.

For the architecture decision behind CLI-first plus optional Hermes native `computer_use`, read `docs/HYBRID_BACKGROUND_COMPUTER_USE.md`.

Generate MCP config:

```bash
cua-driver mcp-config
```

For Claude Code computer-use compatibility, upstream supports:

```bash
cua-driver mcp --claude-code-computer-use-compat
```

Do not call MCP healthy after only checking permissions. Prove a real Calculator flow first.

## 7. Troubleshooting

### `check_permissions` looks wrong

Treat `check_permissions` as informational. Actual health is proven by:

```bash
cua-driver call get_screen_size '{}'
cua-driver call list_apps '{}'
cua state <pid> <window_id>
```

### MCP returns `ClosedResourceError`

Assume the wrapper/client connection died. Do not kill the CUA daemon.

If a stale local wrapper exists, clean only that exact wrapper:

```bash
pkill -f '/Users/kamell/.hermes/bin/cua-driver-mcp-wrapper' 2>/dev/null || true
```

### Screenshot hangs or returns no file

Use the helper:

```bash
cua screenshot <window_id> /tmp/cua-window.png
```

It tries native CUA first, then falls back to:

```bash
/usr/sbin/screencapture -x -l <window_id> /tmp/cua-window.png
```

### Capture mode is slow

Restore fast defaults:

```bash
cua fast
```

### Need upstream CUA updates

Preview first:

```bash
git fetch cua
git log --oneline --left-right --cherry-pick main...cua/main | head -80
```

Do not merge large upstream changes without checking local changes and telling the user the risk.

## 8. Final report checklist

Before replying to the user, include:

- repo path
- current branch
- origin URL
- cua upstream remote URL
- CUA Driver version
- whether global `cua-driver` and `cua` resolve
- whether Calculator, window state, and screenshot tests passed
- any manual permission steps still needed
