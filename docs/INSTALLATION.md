# Installation and setup

This guide sets up the Omni World computer-use agents repo and Cua Driver on macOS.

If you want an AI agent to do this for you, tell it:

```text
Read AGENTS.md, then follow docs/AGENT_SETUP.md and set this repo up.
```

## What gets installed

- The repo at `~/Documents/Projects/labs/cua`.
- Cua Driver.app in `/Applications/CuaDriver.app`.
- Global `cua-driver` command.
- Global `cua` helper command for agent workflows.
- Fast automation defaults: hidden cursor and `capture_mode=ax`.

## Requirements

- macOS on Apple Silicon or Intel.
- Git.
- curl.
- Permission to approve macOS Accessibility and Screen Recording prompts.
- Optional: GitHub CLI, if you want authenticated repo operations.

## 1. Clone the repo

```bash
mkdir -p ~/Documents/Projects/labs
cd ~/Documents/Projects/labs
git clone https://github.com/Omni-World-LLC/computer-use-agents.git cua
cd cua
```

If you already have it:

```bash
cd ~/Documents/Projects/labs/cua
git pull --ff-only origin main
```

Set remotes:

```bash
git remote set-url origin https://github.com/Omni-World-LLC/computer-use-agents.git
git remote set-url cua https://github.com/trycua/cua.git 2>/dev/null || git remote add cua https://github.com/trycua/cua.git
git branch -M main
```

## 2. Install Cua Driver

Install the latest signed release:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/trycua/cua/main/libs/cua-driver/scripts/install.sh)"
```

Or pin a version:

```bash
CUA_DRIVER_VERSION=0.1.2 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/trycua/cua/main/libs/cua-driver/scripts/install.sh)"
```

Start the daemon:

```bash
open -n -g -a CuaDriver --args serve
```

When macOS prompts you, approve:

- Accessibility
- Screen Recording

If prompts do not appear, open System Settings and grant both permissions to CuaDriver.

## 3. Install global commands

The official installer creates `cua-driver`. This repo also installs a higher-level helper named `cua`.

```bash
mkdir -p ~/.local/bin
cp libs/cua-driver/scripts/agent-cli-helper.sh ~/.local/bin/cua
chmod +x ~/.local/bin/cua
```

On Homebrew macOS setups:

```bash
ln -sf /Applications/CuaDriver.app/Contents/MacOS/cua-driver /opt/homebrew/bin/cua-driver
ln -sf ~/.local/bin/cua /opt/homebrew/bin/cua
```

If `/opt/homebrew/bin` is not writable or is not in PATH, add this to your shell profile instead:

```bash
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
```

Verify:

```bash
command -v cua-driver
command -v cua
cua-driver --version
```

## 4. Configure fast defaults

```bash
cua fast
```

This sets:

- cursor disabled
- fast cursor motion for demo mode
- `capture_mode=ax`

Use this after setup and after any screenshot-heavy debugging session.

## 5. Verify with Calculator

```bash
cua status
cua-driver call get_screen_size '{}'
cua calc
cua-driver call list_apps '{}'
```

Find the Calculator PID in `list_apps`, then run:

```bash
cua windows <calculator_pid>
cua state <calculator_pid> <window_id>
cua screenshot <window_id> /tmp/cua-calculator.png
test -s /tmp/cua-calculator.png
```

If the screenshot file exists and is not empty, the install is ready for agentic computer use.

## Common workflows

### Fast unattended automation

```bash
cua fast
cua apps
cua windows <pid>
cua capture <pid> <window_id> ax
```

For deeper architecture notes on Hermes native `computer_use`, the CLI helper, MCP, and parallel background agents, see [Hybrid background computer use](HYBRID_BACKGROUND_COMPUTER_USE.md).

### Visible cursor demo

```bash
cua demo
```

Return to fast mode:

```bash
cua fast
```

### Window screenshot

```bash
cua screenshot <window_id> /tmp/window.png
```

The helper tries native CUA screenshot first, then falls back to macOS `screencapture` if native capture hangs or fails.

### Full screen screenshot

```bash
cua screen /tmp/screen.png
```

### Pull from upstream CUA

This repo keeps the original CUA repo as the `cua` remote:

```bash
git fetch cua
git log --oneline --left-right --cherry-pick main...cua/main | head -80
```

Only merge upstream after reviewing the diff and confirming you want those changes.

## Troubleshooting

### `cua` command not found

Use the direct helper path:

```bash
~/.local/bin/cua status
```

Then fix PATH or symlink it:

```bash
ln -sf ~/.local/bin/cua /opt/homebrew/bin/cua
```

### Permissions still show red

`check_permissions` can be misleading depending on which process asks macOS. Trust real behavior more than the permission text.

Verify actual behavior:

```bash
cua-driver call get_screen_size '{}'
cua-driver call list_apps '{}'
cua state <pid> <window_id>
```

### MCP broke but CLI works

Use the CLI. MCP is optional.

Do not kill the daemon just because MCP disconnected. Restart or reconnect the client wrapper only if needed.

### Screenshot is blank or missing

Use:

```bash
cua screenshot <window_id> /tmp/window.png
```

Then verify:

```bash
test -s /tmp/window.png
```

## Uninstall

Use the official uninstaller:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/trycua/cua/main/libs/cua-driver/scripts/uninstall.sh)"
```

Remove the helper if desired:

```bash
rm -f ~/.local/bin/cua
```

Only remove repo files if you intentionally want to delete the local checkout.
