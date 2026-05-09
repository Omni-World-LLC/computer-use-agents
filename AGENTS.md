# Agent setup contract

This repo is the canonical Omni World computer-use agents repo.

If the user asks you to install, set up, verify, update, or debug this repo, read this file first, then follow `docs/AGENT_SETUP.md` exactly.

## Hard safety rules

- Do not delete, reset, clean, or remove project files unless the user explicitly asks.
- Do not run broad CUA kills such as `pkill -f CuaDriver`, `pkill -f cua-driver`, or `killall CuaDriver`.
- If the CUA MCP server fails, treat that as a wrapper/client problem first. Do not restart the CUA daemon unless the user explicitly asks.
- The desired CUA daemon is `/Applications/CuaDriver.app/Contents/MacOS/cua-driver serve`.
- Prefer CLI-first CUA operation. Use `cua-driver` and the repo helper installed as `cua`.
- Use `capture_mode=ax` for normal automation. Switch to screenshots only when pixels are needed, then restore fast mode.
- Keep remotes stable: `origin` is `https://github.com/Omni-World-LLC/computer-use-agents.git`; `cua` is `https://github.com/trycua/cua.git` for upstream pulls.
- Verify with real commands before reporting success.

## Setup entrypoint

For a fresh machine or broken install, follow:

```text
docs/AGENT_SETUP.md
```

That file is written so an agent can execute the whole setup without needing prior context.

For architecture decisions around Hermes native `computer_use`, CLI-first CUA, MCP, and parallel agents, read:

```text
docs/HYBRID_BACKGROUND_COMPUTER_USE.md
```

## Human entrypoint

For a human friendly guide, use:

```text
docs/INSTALLATION.md
```

## Expected healthy state

```bash
command -v cua-driver
command -v cua
cua-driver --version
cua status
cua fast
```

Expected concepts:

- `cua-driver` resolves globally.
- `cua` resolves globally and wraps common workflows.
- `cua fast` leaves cursor disabled and `capture_mode=ax`.
- `cua screenshot <window_id> <out.png>` writes a real image, falling back to macOS `screencapture` when needed.
- `git status --short --branch` shows `main...origin/main` when the repo is synced.

## Common commands

```bash
# Repo
cd /Users/kamell/Documents/Projects/labs/cua
git status --short --branch
git remote -v

# Upstream sync preview
git fetch cua
git log --oneline --left-right --cherry-pick main...cua/main | head -40

# CUA health
cua status
cua fast
cua calc
cua capture <pid> <window_id> ax

# Direct low level call
cua-driver call get_screen_size '{}'
```
