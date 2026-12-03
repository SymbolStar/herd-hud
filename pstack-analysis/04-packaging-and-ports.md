# 04 — Packaging, portability, distribution, automation

Scope: `pstack-src/pstack/` (canonical), `pstack-src/harness/pstack/claude-code/` (generated port), and `/Applications/DeepSeek Harness.app/Contents/Resources/app.asar/dsh/` — an asar archive, so DSH refs cite package README sections, not lines.

## 1. Two manifests, one plugin directory

`pstack/plugin.json` (619 B) is the schema-addressable manifest: `$schema` = `https://agent-plugins.org/schemas/1.0.0/plugin.schema.json` (line 2), then identity metadata only — no skills, agents, rules, MCP servers, or composition hooks. Schema 1.0.0 here is a *label*, not a plugin model.

`pstack/.cursor-plugin/plugin.json` (722 B) is the operative Cursor manifest: `displayName`, `logo: "assets/logo.png"` (line 12), `category`, `tags`, and the two path pointers that make the directory a plugin at all:

```
"skills": "./skills/",   // line 29
"agents": "./agents/"    // line 30
```

That is the whole declaration surface: 59 skill directories, 2 agents. `docs/` and `assets/` are declared nowhere and ship only because the whole directory ships. No `rules/` or `mcp.json`, though the repo README's generic layout lists both (`repo-README.md:166-177`).

Version `0.15.50` exists in four files and nowhere else — the two manifests plus their port copies — with no `CHANGELOG.md` and no version in the README. License: MIT, `Copyright (c) 2026 Lauren Tan` (`pstack/LICENSE:1-3`). The root `.cursor-plugin/marketplace.json` (`repo-README.md:166-171`) is absent from the extracted tree, so marketplace entries cannot be inspected.

## 2. Install flow

Cursor, one line (`pstack/README.md:17-19`): `/add-plugin pstack` — the repo is a multi-plugin marketplace, each root directory carrying its own `.cursor-plugin/plugin.json`.

Claude Code (`pstack/README.md:24-25`):

```
/plugin marketplace add cursor/plugins
/plugin install pstack@cursor-plugins
```

Two operational facts: third-party marketplaces leave auto-update **off**, so the version stays pinned until `/plugin` → marketplaces → `cursor-plugins` → auto-update, or `claude plugin update pstack@cursor-plugins` (`:28`); and Claude namespaces plugin commands and agents, so `/poteto-mode` becomes `/pstack:poteto-mode` (`:30`).

## 3. The Claude Code port is generated, and thin

Counts: canonical 642 files / 159 md (148 excluding benny's 11); port 628 files / 148 md. `diff -rq` yields 24 differing md files plus directory adds/drops:

- **22 `SKILL.md` files** differ by one inserted paragraph at line 11 and a blank line — e.g. `harness/.../skills/poteto-mode/SKILL.md:11`: "In Claude Code, read [the Claude Code adapter](../../docs/harness/claude-code.md) once per session before you follow this skill." No frontmatter edit: `icon: crown`, `color: yellow`, `disable-model-invocation: true` (`:4-6`) survive verbatim, Cursor-only fields included. The annotation criterion is mechanical and verifiable: the 22 are exactly the skills whose bodies mention a Cursor tool or product name (`Task`, `AskQuestion`, `subagent_type`, `~/.cursor`, `Cursor`); the other 37 mention none and get no note.
- **`README.md`** differs in two link rewrites (benny links become `github.com/cursor/plugins/...` URLs because `automations/` is absent), and **`docs/guide/07-overnight.md`** in one. Nothing else changes, so the port's README still opens with the Cursor `/add-plugin pstack` block.
- **Dropped:** `automations/` (11 md), `assets/logo.png`, `.gitignore`. **Added:** `.claude-plugin/plugin.json`, which `cmp` proves is byte-identical to the canonical `plugin.json` — the generator copies the *neutral* manifest and duplicates it under `.claude-plugin/`, discarding the Cursor manifest entirely.

The real port is `pstack/docs/harness/claude-code.md` (68 lines, identical in both trees), read at runtime: `Task`→`Agent` (`:9`), `AskQuestion`→`AskUserQuestion` (`:10`), skill invocation via `Read` because "The `Skill` tool refuses most pstack skills" (`:12`), `poteto-agent`→`pstack:poteto-agent`, `readonly: true`→`Explore`, `environment: "cloud"`→`isolation: "worktree"`, `claude-opus-5-5-xhigh`→`opus` + `effort: "xhigh"` (`:31-39`), `.mdc` rules→`CLAUDE.md`, and a Cursor-only table whose protocol is one line: `Skipped in Claude Code: <step>. <reason>.`, then continue (`:61`).

So portability is bought with **documentation injection**, not code or prose rewriting. The skills still say `subagent_type`; the adapter tells the reader how to read it.

## 4. Generator and CI

`pstack/README.md:32` names the generator and policy: "after you change pstack, run `node scripts/generate-pstack-harness-trees.mjs` from the repository root and commit the result. ci fails while the generated copy is out of date."

The script is **not in the extracted tree** — only `pstack/` and `harness/pstack/` were extracted, so the repo-root `scripts/` is missing. Its behavior is fully inferable: copy `pstack/` → `harness/pstack/claude-code/`; delete `automations/`, `assets/`, `.gitignore`; replace `.cursor-plugin/` with `.claude-plugin/` holding a copy of the neutral `plugin.json`; insert the adapter sentence into skills that reference Cursor names; rewrite relative links whose targets were dropped.

Consequences:

1. The port is a **build artifact**. Editing it is a lost update; the CI gate is a byte comparison against a fresh generation.
2. The generator is coarse: it rewrites links only where targets disappeared and copies `icon`/`color` into a host that ignores them.
3. A third harness means a new generator branch plus a new adapter doc — the cheapest portability lever in the repo. Version bumps stay manual across four files.

## 5. `automations/benny` — optional by construction

`pstack/automations/benny/` is a dormant pack, not a plugin surface. The manifest exposes only `./skills/` and `./agents/`, and `setup-benny/SKILL.md:9` says it outright: "The plugin manifest exposes only pstack's normal skill root; this file and the two operational files are not slash skills." `benny/README.md:5` agrees. That is why the port drops the directory with zero broken references: optionality is enforced by the manifest, not by convention. Contents: three `disable-model-invocation` skills (triage, reproduce-and-fix, setup), four references including the control-adapter contract, and three templates.

Hook into Cursor Automations (`benny/README.md:9-23`): setup merges the pack into `<repo>/.cursor/automations/benny/`, preserves destination-only files, enables pstack in `.cursor/settings.json` via `{"plugins":{"pstack":{"enabled":true}}}`, keeps user config outside the pack (`.cursor/benny/`), then hands creation to Cursor's built-in `/automate` — "for first-time creation, use built-in `/automate` once for triage and once for repro and fix" (`FOR_AGENTS.md:85`). Result: two Slack-triggered automations — one posts exactly one thread verdict (`[benny:bug]`, `[benny:performance]`, `[benny:other]`) and dedupes into a tracker; the other waits for that marker, brings the app up through a user-supplied control adapter, reproduces twice with screenshots/video, and may open a **draft** PR.

**Frame correction:** benny does not touch Bugbot — `grep -ri bugbot pstack/automations` returns nothing. Bugbot lives in core pstack: `skills/poteto-mode/references/bugbot-triage.md`, `playbooks/babysit.md:9`, `skills/poteto-mode/scripts/watch-pr/github.ts:329` (`isBugbot`). The adapter doc handles Bugbot separately by treating its PR comments as ordinary review threads.

## 6. Portability to DeepSeek Harness

**Ports cleanly**

- **Skill trees.** `pstack/skills/` is a flat root of `<name>/SKILL.md` bundles — precisely what `@deepseek-ai/dsh-skill-filesystem` discovers: "A skill is either a directory bundle `<name>/SKILL.md` or a flat file `<name>.md` at the top level of a scanned root; nested `**/SKILL.md` files are deliberately not discovered." Mount it as `customSkillDirs: [".../pstack/skills"]` (rank 300, §Roots) or copy the bundles into `.dsh/skills` or `~/.dsh/skills`.
- **Frontmatter.** `name` + `description` are required in both; DSH also accepts `disable-model-invocation` and adds `user-invocable`. pstack's `true` becomes `modelInvocable: false` — exactly its "runs only when you type `/poteto-mode`" intent. `icon`/`color` are inert.
- **Resources.** `references/`, `scripts/`, `assets/` inside a bundle do not trigger refresh (only `SKILL.md` and frontmatter do).
- **Human entry.** User-invocable skills surface as slash commands, so `/poteto-mode` survives — but **without** the `/pstack:` prefix; names are global in the merged catalog and collide by root rank, so generic ones (`recall`, `teach`, `how`, `why`) need renaming.
- **Always-on guidance.** `AGENTS.md`/`CLAUDE.md` chains replace `.cursor/rules/*.mdc` (`@deepseek-ai/dsh-agent-instructions`); the guide can ship there.

**Needs adaptation**

- **Agents → presets.** `pstack/agents/poteto-agent.md:2-6` is a Cursor subagent *type* (`is_background: true`, `model: claude-opus-5-5-xhigh-fast`). DSH has no markdown agent-type format: the equivalent is an `@deepseek-ai/dsh-agent-preset` entry (a `plugins` list) or a `dsh-tool-subagent` row with `agentPreset`; persona is composition, not a file.
- **Model roles.** `setup-pstack` writes `~/.cursor/rules/pstack-models.mdc` with per-role `model effort` lines (`skills/setup-pstack/SKILL.md:8,48`), which `poteto-mode/SKILL.md:88` reads. DSH has no rules directory: the mapping becomes `dsh-tool-subagent` `agentOptions {provider, model, reasoningEffort}`, `modelSelectionSettings`, and an `allowedAgentPresets` enum. Cursor slugs do not resolve; the role table must be rewritten against real routes.
- **Delegation semantics.** `readonly` → a preset with a tool filter; `resume` → `send_message`/cold resume; `environment: "cloud"` → the optional `dsh-experimental-tool-worktree` bundle (off by default) or nothing; background execution is the default.
- **Distribution.** No `/add-plugin`, no `marketplace.json`. A DSH bundle is an npm package whose `package.json` declares `dsh.manifestVersion`, `dsh.bundle.patch` (`cordis.patch.yml`), and `engines.dsh` (`dsh-package-manifest` §Use this package), installed by `plugin_manager`/pnpm from a registry, git, or path (`dsh-plugin-manager`). A pstack bundle would be a wrapper package whose patch mounts `dsh-skill-filesystem` with `customSkillDirs`. Plugin-market indexes are HTTP JSON documents, not a git repo of plugin directories.
- **Commands.** DSH commands are code (`ctx.commands.register`, `dsh-commands` §Registering a command), not markdown, so pstack's "everything is a user-invocable skill" style mostly carries; handlers and attachments do not.

**Fundamentally Cursor-specific**

The `.cursor-plugin/` layout and agent-plugins schema, `marketplace.json`, `/add-plugin pstack`, the `pstack:` namespace, `.cursor/settings.json`, the `~/.cursor/plugins/` cache path that `poteto-agent.md:10` tells agents to search, `~/.cursor/projects/*/agent-transcripts`, `icon`/`color`, Cursor model slugs, `AskQuestion`, cloud agents, Bugbot, and Automations/Slack intake. DSH's nearest automation primitive is `dsh-schedule` (cron/interval reminders into a session) plus background jobs — no Slack trigger, no webhook intake, no `/automate`.

**Bottom line:** most of the markdown is host-neutral because it is about method, not tools. Ports are cheap because the seam is one 68-line table and one generated paragraph; what does not port is everything that is a *platform* — agents-as-types, model slugs, automations.
