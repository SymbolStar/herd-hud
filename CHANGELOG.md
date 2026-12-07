# Changelog

All notable changes to Herd HUD are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and versions use [Semantic Versioning](https://semver.org/).

## [0.4.1] — 2026-12-07

### Changed
- **Settings window** — moved from a single scrolling column to a sidebar navigation (外观 / 显示 / 通知), so the panes stay readable as we add more settings.
- **Squad section** — now hides when no member is running, so a machine that doesn't share the author's sessions no longer shows a panel of 未运行 rows.

### Fixed
- Post-compaction context and background squad rows (from main).
- Usage updates no longer freeze after Herdr log compaction (from main).

## [0.4.0] — 2026-12-03

### Added

- **Squad membership** — added **kelly** (`1a052cd2…`, cwd `~/brain`, Herdr pane
  `w2:pG`) to the Brain squad in both the HUD and the DSH board; the role is a
  placeholder (编队成员 · 待定) until the team assigns one. The DSH architecture
  diagram gained a fourth branch with a 待接入 runtime placeholder.
- **Per-agent Claude usage** — Claude rows now show context tokens / effective
  auto-compaction window plus a rolling output tokens-per-second figure, computed from the
  transcript tail (`usage` + request start/finish timestamps). The badge is
  colour-coded by context pressure (green/amber/red) with a cyan rate, and the
  same badge is rendered inside the squad tree, including background members.
  Tooltips carry the exact counts and model name.
- **Background squad rows** — squad members without a Herdr pane (`brain design`,
  `nexus dev`) now appear as read-only rows with usage; a colliding Herdr pane
  title is renamed to its real registry session name (`autolink-nexus-03`).
- **Live squad view** — the HUD side column gets a collapsible **编队** section
  drawn as an architecture tree (lead `brain design` → `brian flow` / `agent hub
  dev` / `nexus dev`) with roles and live statuses, plus matching chips in the
  top strip. Statuses come from Herdr rows and `~/.claude/sessions` for the
  background sessions; clicking a pane-hosted member jumps to Herdr.
- **Adjustable panel typography** — the settings window gains an 外观 section
  with a 面板字号 slider (85%–160%, default 115%) and reset; panel fonts are now
  scale-aware and update live while the panel keeps its size. The usage badge
  base size is 11 pt so the new context/t-s line stays readable.
- **Settings window** — a gear button in the HUD (and the menu-bar `设置…` item)
  opens a settings window where you can pick and preview the completion sound and
  toggle squad completion alerts.
- **Pixel-art magpie logo (Claude Code icon style)** — the app icon and the
  completion toast now use a clay-orange pixel mascot on a dark rounded square
  (`agent-hud/Assets/magpie-pixel.svg`, generated `.icns`/PNG), inspired by the
  Claude Code pixel-mascot icon.
- **Completion sounds** — nine custom chimes ship in
  `agent-hud/Assets/Sounds` (喜鹊啾啾 / 双音铃 / 木琴 / 星光 / 木块 / 柔铃 /
  数字嗒 / 啄木 / 空气音). The menu-bar **完成提示音** submenu previews and
  selects one; default is 木琴 (marimba).
- **Squad completion alerts** — the HUD watches the four `Brain 编队` sessions and
  fires one alert (title/body/role + system sound) when a member finishes a turn
  (working → idle/done, including the background `brain design` session from
  `~/.claude/sessions`). Menu items toggle the alerts and send a test. Ad-hoc
  builds cannot post Notification Center banners, so the app falls back to an
  in-app top-right toast plus the Glass sound.
- **Squad view** — the DSH board renders a squad card above the agent sections:
  a lead, one role per member, live status dots, and `未运行` placeholders for
  stopped sessions. The built-in `Brain 编队` groups `brain design` (负责人),
  `brian flow` (Brain 侧设计), `agent hub dev` (Her 侧接入) and `nexus dev`
  (Nexus / Core 侧), matched by session id first and by name as a fallback.
  Member rows also carry their role badge. Override via the plugin row's
  `squads` config. The card is drawn as an SVG architecture diagram: lead on
  top, one branch per member, live status dots, and dashed edges to the runtime
  interfaces each side owns (Nexus MCP / MQTT / Core).
- **Release artifacts** — pushing a `v*` tag runs
  `.github/workflows/release.yml`: it refuses a tag that disagrees with
  `VERSION`, runs the unit tests, builds a **universal** (arm64 + x86_64) app
  and publishes a GitHub Release with `AgentHUD-<version>.zip` and its SHA-256.
  `agent-hud/build.sh` takes `ARCHS` (default: the host only) and
  `scripts/package.sh` reproduces the artifact locally. (#11)
- **Settings registry** — `agent-hud/Sources/Settings.swift` declares every
  `UserDefaults` key the app owns plus the validation for values that need it,
  replacing nine bare string literals spread over five files. Keys are
  unchanged, so existing installs keep their settings. (#12)
- **Adjustable recent limit** — the panel's "most recently active N" was a
  hardcoded 10; it is now a setting (3–50, default 10) with a slider in the
  settings window's new 显示 section, applied without a restart. (#12)

### Fixed

- The "其他" group for agents without a Herdr workspace is now always listed
  last. It previously appeared wherever its most recently active agent fell in
  the activity order, which contradicted the code's own comment on the
  grouping function. (#7)
- Release builds no longer rename the Swift module. Naming the per-architecture
  slices made `swiftc` derive the module from the output filename, silently
  turning `AgentHUD` into `main`; the module name is now pinned. (#11)
- `scripts/release.sh` requires a real `## [version]` heading (a link reference
  alone used to satisfy it) and refuses more than one `[Unreleased]` section,
  which is how this file ended up with two. (#11)

## [0.3.0] — 2026-11-25

### Added

- **Agents grouped by Herdr workspace** — the side column now lists agents under
  workspace section headers (label and count), matching the Herdr TUI's
  workspace structure. Groups appear in most-recent-activity order, and agents
  without a workspace are collected in an "其他" group. Within a group the
  most-recent-activity order is unchanged. (#3)
- **Collapsible workspace sections** — click a workspace header to fold or
  unfold its agents. A chevron (▸ folded, ▾ unfolded) shows the state, and the
  folded set is remembered across restarts (`AgentHUD.collapsedWorkspaces`). (#3)
- **Continuous integration** — `.github/workflows/ci.yml` runs on every pull
  request and on pushes to `main`: the DSH plugin's syntax and both test files
  on ubuntu, and `agent-hud/build.sh` plus version-stamping assertions on
  macOS. (#4)
- `--dump` JSON rows carry the agent's `workspace` label. (#3)

### Changed

- `dsh-claude-agents/package.json` reuses `0.3.0`, a version it also carried at
  `v0.1.0`. The package is private, so the only effect is that an old install
  reports the same version string as this release.

## [0.2.0] — 2026-11-25

First versioned release, covering everything since the initial commit.

### Added

- **pi agent support** — the HUD and DSH board recognise Herdr's `pi` agent
  kind with a `π` badge (blue), type filter chip, and locale strings. The sort
  order is claude → opencode → codex → pi. (#1)
- **Short pi session names** — pi titles like `π - litellm额度 - gongchenhao`
  are trimmed to just the session name (`litellm额度`). Unnamed sessions fall
  back to the directory name. (#1)
- **Foldable side column** — a `›` button in the header folds the right-edge
  column into a slim 34 × 150 pt tab showing coloured status discs (blocked /
  working / done / idle). Click anywhere on the tab to unfold. The state is
  remembered across restarts. (#2)
- **Drag-to-resize** — the unfolded side column can be resized by dragging any
  edge or corner (width 140–520 pt, height 200 pt to screen height). The size
  is remembered; a menu-bar item resets to the config default. (#2)
- **Version stamping** — `VERSION` file at the project root drives the app's
  `Info.plist`, build output, log line, menu-bar label, and `--dump` JSON. A
  `scripts/release.sh` helper validates and tags releases.

### Fixed

- **Board test isolation** — `board.test.mjs` no longer leaks the default
  remote machine into route tests, which caused failures on hosts with herdr
  installed. (#1)

### Changed

- The DSH plugin `cleanTitle` now strips the leading `π` glyph (same treatment
  as `claude`, `opencode`, `codex`, `oc`).
- `Counts` gains a separate `done` field (still included in `other`).
- `package.json` version aligned to the project-wide `VERSION` file (was
  `0.3.0`, now `0.2.0` to match the first tagged release).

## [0.1.0] — 2026-11-24

Initial commit: macOS floating HUD + DSH sidebar board, Herdr socket and
remote-machine integration, click-to-jump via cmux.

[0.4.1]: https://github.com/SymbolStar/herd-hud/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/SymbolStar/herd-hud/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/SymbolStar/herd-hud/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/SymbolStar/herd-hud/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/SymbolStar/herd-hud/releases/tag/v0.1.0
