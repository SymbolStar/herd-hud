# Agent HUD

A tiny native macOS app that docks a translucent panel to the right edge of the
desktop and shows the live status of every Herdr-managed agent — local and
remote — as a status-bar companion.

- **Two layouts** (switch with the small “顶部 / 侧边” button in the panel or
  from the menu bar menu; the choice is remembered):
  - **右侧竖列** — 160 pt floating column at the right edge with one row per agent,
    showing the same set as the top bar: the 10 most recently active agents
    (`最近7 / 全部` toggle in the footer). Below 220 pt the rows switch to a compact
    two-line form (name + status/age, badges hidden) and the header/footer shrink.
  - **顶部横向** — a 42 pt strip spanning the top of the screen with scrollable
    agent chips. It shows the 10 most recently active agents (`最近7 / 全部` toggle).
    Recent-activity data comes from observed changes and the Claude session
    registry's `updatedAt`, persisted across restarts.
- **Desktop panel**: floating, always-on-top, all spaces, no Dock icon. Working
  and blocked agents pulse. Rows are ordered by most recent activity (Herdr's
  last state-change sequence seeds the order until the HUD observes a terminal
  revision/status change, then real timestamps take over); the right edge shows
  “just now / 3m / 2h”. Each layout remembers its own dragged position.
- **Click to jump**: clicking a row focuses that agent in Herdr and brings the
  cmux workspace hosting the Herdr TUI to the front. The HUD reads the Herdr
  client process's cmux workspace id and asks cmux (via its AppleScript
  dictionary) to `select tab` / `activate window`; nothing writes to cmux.
  The first click may ask macOS to allow "Agent HUD" to control cmux —
  without that permission it falls back to merely activating cmux.
- **Menu bar**: `◉N` running count (plus `⚠︎M` when agents are waiting for
  confirmation). Menu: show/hide panel, move to the screen under the pointer,
  refresh, quit.
- **Per-agent usage** — each Claude row shows `ctx 378k/1M · 22 t/s`: current
  context tokens (input + cache tokens from the latest assistant message) over
  the model's context limit, plus a rolling output rate. The limit comes from
  `CLAUDE_CODE_MAX_CONTEXT_TOKENS` in `~/.claude/settings.json` (falling back to
  per-model defaults). The model name is shown inline (`Opus 5.5`, `Opus 5`, …)
  before the context figure; hover shows exact counts. Usage is read by
  incrementally tailing `~/.claude/projects/*/<session>.jsonl`, never rescanning
  whole transcripts. The badge is colour-coded by context pressure (green <60%,
  amber 60–85%, red ≥85%) with a cyan t/s figure, and it appears both on agent
  rows and inside the squad tree — including background members such as
  `brain design` that have no Herdr row. Those background squad members are also
  listed as read-only agent rows (no click-to-jump); a Herdr pane whose title
  collides with a squad member is renamed to its registry session name.
- **Live squad view** — a collapsible **编队** section at the top of the side
  column shows the Brain squad as an architecture tree: `brain design` (负责人)
  fanning out to `brian flow` / `agent hub dev` / `nexus dev` / `kelly`, each with its role
  and live status (`运行中 / 等待确认 / 空闲 / 完成 / 未运行`), plus a present/active
  summary. The top bar carries the same four members as chips. Pane-hosted
  members jump on click; the background `brain design` / `nexus dev` statuses come
  from `~/.claude/sessions`. The collapsed state is remembered across restarts.
- **Adjustable panel typography** — Settings → 外观 has a **面板字号** slider
  (85%–160%, default 115%) with a reset button. Every font in the panel goes
  through a scale-aware helper, so the change applies live; the panel width and
  height stay as the user set them.
- **Settings window** — a gear button in the panel (vertical footer and top bar)
  or the menu-bar **设置…** item opens a settings window with a sidebar:
  **外观** (panel text scale), **显示** (how many recently active agents the
  panel lists, 3–50) and **通知** (toggle squad alerts, pick/preview any of the
  nine completion sounds). The open pane is remembered across restarts.
  Changes apply immediately and persist in `UserDefaults`; every key the app
  owns is declared in `Sources/Settings.swift`.
- **Squad completion alerts**: when a Brain squad agent (`brain design`,
  `brian flow`, `agent hub dev`, `nexus dev`) finishes a turn — status goes
  working → idle/done, including the background `brain design` session read from
  `~/.claude/sessions` — the HUD posts a completion notification with a system
  sound. The ad-hoc build is not allowed to use Notification Center
  (`Notifications are not allowed for this application`), so it falls back to an
  in-app top-right toast. The toast and the app icon share a **pixel-art magpie
  mascot in the Claude Code icon style**: warm clay orange (`#D97757`) pixels on
  a dark rounded square, cream belly/face, tuft and tail fan, with a green
  completion badge on the toast. The completion chime is selectable (nine
  candidates, e.g. 喜鹊啾啾 / 柔铃 / 数字嗒 / 木琴 / 星光 …, menu **完成提示音**,
  previewed on pick; default 木琴):

![Pixel magpie logo](Assets/magpie-pixel.png)
  Menu: **编队完成通知** (on/off) and **测试完成通知**. `--notify-test` fires the
  test alert at launch.
- **Data**: local Herdr unix socket (`session.snapshot`) every 2 s; remote
  machines through the local Herdr CLI `--machine <label> api snapshot` (15 s
  cache, retries after 8 s on failure). No SSH credentials are read or stored.
- **Agents**: Claude, OpenCode, Codex, pi. Filters: the panel shows active agents
  (working/blocked) by default; the footer toggle reveals idle ones.

## Build

```sh
./build.sh
```

Produces `build/Agent HUD.app` (ad-hoc signed, macOS 13+). Swift is the only
dependency (Xcode Command Line Tools); there is no Xcode project and no
external package.

By default the app is built for the host architecture only. Set `ARCHS` to
build other slices — release artifacts are universal:

```sh
ARCHS="arm64 x86_64" ./build.sh
```

## Test

```sh
./test.sh
```

Compiles the real sources (minus `main.swift`) together with `Tests/main.swift`
into a throwaway binary and runs the assertions. No XCTest and no SwiftPM, so
`swiftc` stays the only requirement; CI runs it on every pull request.

Covered: the settings registry (unique keys, shipped key names, range clamping
and unset-value fallbacks), pi session-name trimming, name disambiguation,
counts, which status
counts the header and tab show (the StatusSummary rule: running always, the
rest when non-zero), row ordering (activity, then Herdr sequence, then status
rank, then local before remote, then kind, then name), workspace label
resolution, workspace grouping
(including the "其他" bucket staying last), and remote-machine row ids.

Each ordering rule has an assertion that fails when that rule alone is removed,
so the suite guards the tie-breaking order rather than just the happy path.

## Run

```sh
./run.sh          # open build/Agent HUD.app
./run.sh stop     # stop it
```

Or open `build/Agent HUD.app` in Finder. To keep it around, drag it to
`/Applications`. Auto-start at login: **System Settings → General → Login
Items → +** and pick `Agent HUD.app`.

## Configuration

Optional `~/.config/agent-hud/config.json` (created with defaults on first
run):

```json
{
  "machines": ["symbol-150-jms"],
  "refreshSeconds": 2,
  "remoteRefreshSeconds": 15,
  "panelWidth": 160,
  "panelHeightFraction": 0.76,
  "layout": "vertical"
}
```

`layout` accepts `"vertical"` (right column) or `"horizontal"` (top strip); the
in-app switch overrides it and is remembered in UserDefaults.

`panelWidth` and `panelHeightFraction` set the side column's default size. Drag
any edge or corner of the unfolded column to resize it (width 140–520 pt,
height from 200 pt up to the screen); the dragged size is remembered and
overrides the config. Menu-bar item “侧边栏恢复默认大小” goes back to the
config values. The folded tab and the top strip keep a fixed size.

`squad` defines the agents the **编队** section watches and the completion alerts
follow. Omit it to keep the built-in Brain squad; set `"squad": {"members": []}`
to turn the feature off. Each member needs a `sessionId` (from
`~/.claude/sessions`); `name`, `role` and `lead` are optional:

```json
"squad": {
  "name": "My squad",
  "members": [
    { "sessionId": "cefa7b99-…", "name": "lead agent", "role": "coordinates", "lead": true },
    { "sessionId": "54bf2f2c-…", "name": "worker", "role": "builds" }
  ]
}
```

The section only appears once at least one member is running, so an install that
does not share the author's sessions no longer shows a panel of 未运行 rows.

`machines` must match Herdr saved machine labels (`herdr machine list`).
`HERDR_BIN` and `HERDR_SOCKET_PATH` environment variables override the binary
and socket paths. Panel position is remembered when you drag it; use the menu
item “移到鼠标所在屏幕” to snap it to another display.

## Diagnostics

- `AgentHUD --dump` — one-shot JSON board (local + remote), useful to check the
  data plane without the window.
- `~/Library/Logs/AgentHUD.log` — launch, board counts, remote failures, focus jumps.
- `AgentHUD --cmux-workspace` — print the detected cmux workspace UUID that hosts
  the Herdr TUI (empty output means the Herdr client process was not found).
- `AgentHUD --cmux-focus` — perform the jump once, headlessly.

## Notes

- Remote snapshots need SSH to the machine; the first call on a cold link can
  take several seconds, and Herdr's own SSH helper may time out on the first
  try — the HUD retries automatically.
- Adding `ControlMaster` to `~/.ssh/config` for the remote machine and its jump
  host makes remote refreshes nearly instant.
- The panel is a non-activating `NSPanel`: clicking it does not steal focus from
  your editor.
