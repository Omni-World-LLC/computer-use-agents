# Hybrid background computer use architecture

This repo should use CUA in a hybrid way:

- Use Hermes native `computer_use` when an in-session model needs screenshots returned directly as multimodal tool results.
- Use the CLI-first `cua` helper as the canonical substrate for installs, debugging, subagents, scripts, cron jobs, and parallel background workflows.
- Avoid MCP as the primary operating surface. It is useful as an implementation detail, but stale stdio sessions are harder to debug than short CLI calls.

## What Hermes native computer_use adds

Hermes' native macOS computer-use skill is a model-agnostic wrapper around Cua Driver. It exposes one compact tool:

```text
computer_use(action="capture", mode="som", app="Safari")
computer_use(action="click", element=7, capture_after=true)
computer_use(action="type", text="hello")
computer_use(action="key", keys="return")
```

Good ideas to keep:

1. One action-discriminator schema. A single tool with `action` is easier for models than 20 raw CUA tools.
2. Capture first, click by element index, verify after actions.
3. `capture_after=true` to save a round trip.
4. App-scoped capture to avoid noisy desktop state.
5. Safety gates for key combos and dangerous typed shell payloads.
6. Multimodal tool result shaping: text summary plus screenshot image.
7. Text-only fallback with `mode=ax`.

## Current native limitations

As of the inspected Hermes implementation, native `computer_use` still has important tradeoffs:

1. It starts and caches a long-lived `cua-driver mcp` stdio session per agent process.
2. It keeps sticky `_active_pid` and `_active_window_id` in process memory after capture.
3. That sticky state is convenient for one agent, but less ideal for multiple agents sharing one process or for replayable scripts.
4. It depends on MCP staying healthy. A broken stdio session can produce failures even when the underlying CLI works.
5. The inspected backend had `drag` stubbed as unsupported even though newer Cua Driver CLI exposes a `drag` tool.
6. It picks a target window internally. For parallel workflows, explicit `pid` and `window_id` are more deterministic.
7. Its default version pin/docs may drift from the installed driver version unless maintained.

## Why CLI-first stays canonical

The `cua` helper should remain the canonical operational surface because it is:

- stateless per command
- easy to call from any agent, shell, cron job, or script
- inspectable and debuggable with normal logs/stdout/stderr
- compatible with parallel agents when commands carry explicit `pid` and `window_id`
- resilient when MCP wrappers break
- easy to wrap into higher-level tools later

The helper now includes native-inspired actions:

```bash
cua capture <pid> <window_id> [ax|som|vision] [out.png]
cua click <pid> <window_id> <element_index>
cua click-xy <pid> <x> <y>
cua type <pid> <text>
cua key <pid> <key>
cua hotkey <pid> <key1> [key2 ...]
cua scroll <pid> <direction> [amount] [window_id] [element_index]
cua drag <pid> <from_x> <from_y> <to_x> <to_y>
cua set <pid> <window_id> <element_index> <value>
```

These commands keep the native mental model but avoid hidden state.

## Recommended workflow for one agent

Use native `computer_use` if the tool is already available in the current Hermes session and the task benefits from inline screenshots:

```text
computer_use capture mode=som app=Safari
computer_use click element=7 capture_after=true
```

Use CLI for setup, debugging, repeatable workflows, and anything where you need exact command logs:

```bash
cua fast
cua apps
cua windows <pid>
cua capture <pid> <window_id> ax
cua click <pid> <window_id> <element_index>
cua capture <pid> <window_id> som /tmp/verify.png
```

## Recommended workflow for parallel agents

Use one writer per app/window and many readers.

- Reader agents can call `cua apps`, `cua windows`, `cua state`, `cua screenshot`, and `cua capture ... ax` to inspect.
- Writer agents own a specific `(pid, window_id)` pair and are the only agents allowed to click/type/key/scroll/drag in that window.
- Avoid two writers in the same app window unless they coordinate through a lock file.
- Re-capture after every state-changing action.
- Treat element indices as scoped to the last capture for that exact `(pid, window_id)`.

Simple lock pattern:

```bash
LOCK=/tmp/cua-lock-${pid}-${window_id}
if mkdir "$LOCK" 2>/dev/null; then
  trap 'rmdir "$LOCK"' EXIT
  cua click "$pid" "$window_id" "$element_index"
  cua capture "$pid" "$window_id" ax
else
  echo "window is owned by another writer: $LOCK" >&2
  exit 75
fi
```

## Capture mode policy

Default:

```bash
cua fast
```

This sets `capture_mode=ax` and disables cursor animation.

Use `ax` for speed:

```bash
cua capture <pid> <window_id> ax
```

Use `som` when a vision model needs the screenshot plus element map:

```bash
cua capture <pid> <window_id> som /tmp/window-som.png
```

Use `vision` for pixels only:

```bash
cua capture <pid> <window_id> vision /tmp/window.png
```

After screenshot-heavy work, restore:

```bash
cua fast
```

## What to port upstream or into Hermes later

1. Add a CLI backend option to Hermes native `computer_use` so it can call `cua` short-lived commands instead of keeping a long-lived MCP stdio session.
2. Make native `computer_use` accept explicit `pid` and `window_id` fields to avoid sticky active-window state for parallel workflows.
3. Implement drag in native backend using the Cua Driver `drag` CLI/tool.
4. Add screenshot fallback to native backend for the same reliability as `cua screenshot`.
5. Add a lock/lease convention for state-changing actions in shared windows.
6. Keep the native compact schema and multimodal response shaping. Those are the best parts of the native tool.

## Decision

Do not replace the CLI-first stack with native `computer_use` wholesale.

Use native `computer_use` as a high-level convenience layer when available. Keep the repo's `cua` helper as the reliable, parallel-safe control plane. The best long-term direction is a hybrid: native schema and multimodal ergonomics on top, stateless explicit CLI operations underneath.
