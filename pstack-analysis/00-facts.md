# pstack 0.15.50 - fact sheet

- Canonical source: github.com/cursor/plugins -> pstack/ (Cursor official plugin marketplace repo)
- Author: Lauren Tan (poteto), Cursor; React Compiler core team
- License: MIT; plugin schema: agent-plugins.org 1.0.0
- Repo stats (2026-12-02): cursor/plugins 20,860 stars, 20.4 MB, pushed 2026-12-01
- Install: Cursor '/add-plugin pstack'; Claude Code '/plugin marketplace add cursor/plugins' + '/plugin install pstack@cursor-plugins'
- Default models: code/prose/judgment claude-opus-5-5-xhigh-fast; trivial edits claude-opus-5-5-high-fast; review panel fable-5-2-high / opus-5-5-high-fast / gemini-4-neon-xhigh; no role above xhigh

## Counts

| item | count |
|---|---|
| top-level skills (SKILL.md) | 59 |
| - principle skills | 24 |
| - other skills | 35 |
| playbooks (poteto-mode) | 22 |
| subagents (agents/) | 2 |
| guide pages (docs/guide) | 11 |
| md files (canonical, excl. port) | 159 |
| md lines (skills) | 4093 |
| md lines (docs+agents) | 1288 |
| TS/JS code lines under skills/ | 21968 |
| TLA+ corpus files | 39 |
| Lean corpus files | 11 |
| Mermaid golden files | 55 |
| Claude Code port: differing md of 133 | 22 |

## Directory tree (canonical)
```
  pstack
  pstack/.cursor-plugin
  pstack/agents
  pstack/assets
  pstack/automations
  pstack/automations/benny
  pstack/docs
  pstack/docs/guide
  pstack/docs/harness
  pstack/skills
  pstack/skills/architect
  pstack/skills/arena
  pstack/skills/automate-me
  pstack/skills/benchmark-checklist
  pstack/skills/blast-radius
  pstack/skills/bro
  pstack/skills/correct
  pstack/skills/create-formal-verification-skill
  pstack/skills/create-verification-skill
  pstack/skills/figure-it-out
  pstack/skills/how
  pstack/skills/in-your-own-words
  pstack/skills/interrogate
  pstack/skills/ketchup
  pstack/skills/ketchup-video
  pstack/skills/maintain-formal-verification-skill
  pstack/skills/maintain-verification-skill
  pstack/skills/make-bot-ui
  pstack/skills/no-comments
  pstack/skills/poteto-help
  pstack/skills/poteto-mode
  pstack/skills/principle-attack-the-premise
  pstack/skills/principle-boundary-discipline
  pstack/skills/principle-build-the-lever
  pstack/skills/principle-encode-lessons-in-structure
  pstack/skills/principle-exhaust-the-design-space
  pstack/skills/principle-experience-first
  pstack/skills/principle-explain-the-number
  pstack/skills/principle-fix-root-causes
  pstack/skills/principle-foundational-thinking
  pstack/skills/principle-guard-the-context-window
  pstack/skills/principle-laziness-protocol
  pstack/skills/principle-make-operations-idempotent
  pstack/skills/principle-migrate-callers-then-delete-legacy-apis
  pstack/skills/principle-minimize-reader-load
  pstack/skills/principle-model-the-domain
  pstack/skills/principle-never-block-on-the-human
  pstack/skills/principle-outcome-oriented-execution
  pstack/skills/principle-prove-it-works
  pstack/skills/principle-redesign-from-first-principles
  pstack/skills/principle-separate-before-serializing-shared-state
  pstack/skills/principle-sequence-verifiable-units
  pstack/skills/principle-subtract-before-you-add
  pstack/skills/principle-test-behavior-not-implementation
  pstack/skills/principle-type-system-discipline
  pstack/skills/recall
  pstack/skills/reflect
  pstack/skills/reframe
  pstack/skills/setup-pstack
  pstack/skills/sharpen
  pstack/skills/show-me-your-work
  pstack/skills/statechart
  pstack/skills/swarm
  pstack/skills/tdd
  pstack/skills/teach
  pstack/skills/technical-writing
  pstack/skills/typescript-best-practices
  pstack/skills/unslop
  pstack/skills/why
```
