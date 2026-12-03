# pstack skill catalog (everything except the 24 `principle-*` skills and `poteto-mode`)

Source: `pstack-src/pstack`, plugin v0.15.50 (`plugin.json:4`), MIT. 34 skills, 24,465 words of SKILL.md prose. Purposes are frontmatter `description`, trimmed.

One fact governs the slice: **33 of 34 declare `disable-model-invocation: true`.** They are slash commands a human types, not tools the model picks; only `setup-pstack` omits it. Nothing here competes for model attention, and everything depends on a human remembering it exists. `poteto-help` exists to fix that, with a 34-row routing table (`poteto-help/SKILL.md:66-100`).

## 1. Catalog

| Skill | Purpose (frontmatter, trimmed) | Category | Key artifact |
|---|---|---|---|
| architect | Types and module shape before code | Design | two shapes, one picked (`:9`) |
| arena | N candidates, pick a base, graft | Parallel | artifact + note (`:48`) |
| automate-me | Conventions into a `-mode` skill | Meta | `<handle>-mode/SKILL.md` |
| benchmark-checklist | Vet a perf number first | Verify | verdict, range, limiter (`:31`) |
| blast-radius | What a change breaks elsewhere | Verify | fact proven or unproven (`:40`) |
| bro | Restate the last message plainly | Prose | restatement |
| correct | Make repeated mistakes impossible | Meta/repo | check per class (`:17`) |
| create-formal-verification-skill | Verify costly, under-tested code | Verify | `verify-<area>` + coverage |
| create-verification-skill | Skill that drives the app like a user | Verify | `verify-<app>/` |
| figure-it-out | Playbook when no narrower one fits | Orchestration | phases + trail (`:52`) |
| how | Architecture, flow, placement | Understand | explanation |
| in-your-own-words | Restate the user's goals | Understand | restatement |
| interrogate | Adversaries break a change | Review | findings + commands (`:30`) |
| ketchup | Catch up since the last message | Catch-up | visuals + calls |
| ketchup-video | Same, as a subtitled video | Catch-up | silent mp4 |
| maintain-formal-verification-skill | Re-align verification after changes | Verify | sync/updated/bug/blocked |
| maintain-verification-skill | Keep the verify map honest | Verify | `clean`/`changed`/`blocked` (`:15`) |
| make-bot-ui | UI that wakes a Grok Bot | Ops | server + tailnet URL |
| no-comments | Spawn Comment Sicko, fix findings | Build/clean | deletion count (`:24`) |
| poteto-help | Route users to a skill | Ops | answer + prompt |
| recall | Recent context as a brief | Understand | capsule (`:28`) |
| reflect | Learnings routed to skill edits | Meta | Accepted/Rejected/Backlog (`:15`) |
| reframe | Expert words, rewrite description | Understand | 8-12 terms (`:11`) |
| setup-pstack | Model per role, budget | Ops | `pstack-models.mdc` |
| sharpen | Deeper, not bigger | Understand | rewritten prompt (`:14`) |
| show-me-your-work | Reviewable decision trail | Orchestration | `decisions.tsv` (`:13`) |
| statechart | TLA+/Lean 4 model as Mermaid | Verify/design | `.mmd` + `report.md` |
| swarm | N workers, drain, one report | Parallel | report + gaps (`:41`) |
| tdd | Failing test first, when cheap | Build | regression test |
| teach | Make a person understand it | Understand | diagram series |
| technical-writing | Diátaxis/Google/STE standard | Prose | doc, PR body |
| typescript-best-practices | TypeScript rules | Prose/code | rule table (`:12`) |
| unslop | Cut AI tells | Prose | edited text |
| why | Rationale from the record | Understand | cited read (`:9`) |

## 2. Anatomy of a SKILL.md

Four parts, always: frontmatter, a one-sentence thesis, a numbered or phased procedure, an output contract. Frontmatter carries only `name`, `description`, `disable-model-invocation` (one adds `paths:`, one adds `icon`/`color`). The description doubles as the trigger spec, written as literal user phrasing: `"Use for \"interrogate\", \"adversarial review\""` (`interrogate:3`).

- **One-liner.** `why` is 9 lines: answer from the record and cite authors (`why:9`). `in-your-own-words` is 7. No procedure, because the task needs no orchestration.
- **Phased state machine.** `arena` opens "Open a todolist with one entry per phase", then Phase A→F, each naming its exit condition (`:9`). `interrogate` reuses it by reference — "Run Phase A steps 3 and 4 and Phase B of the **arena** skill" (`:17`): composition, not duplication. `create-verification-skill` instead gates on proof: "A generated skill that was never executed is a draft, not a deliverable" (`:40`).

What separates these from prompt templates: an artifact per skill (`chart.mmd`, `decisions.tsv`, a PR); explicit refusals, e.g. `tdd` skips "when the test path is unclear, expensive, integration-heavy, or not requested" (`:3`); real exit codes (`statechart:116-119`); and cross-skill routing by bolded name.

## 3. Deep dives

**statechart**
- The only skill with a real toolchain: 497 files, 4.5 MB of TypeScript, a `fast-check` corpus, `references/render.md` pinning `pele@1.9.0`.
- A manual, not a prompt: toolchain resolution order (`:38`), exit `0` meaning "a closed proof that uses at most `propext`, `Classical.choice`, and `Quot.sound`" (`:116`), a 500-state budget (`:127`).
- Soundness is enforced on the *presenter*: a view "can never hide the target theorem, any node with `sorry` or a failing step" (`:110`).
- It returns to reality: "replay each bug path against the real code… If a bug does not occur, treat the model as wrong" (`:138`).

**create-verification-skill / maintain-verification-skill**
- The control-skill pattern: a project-local skill written for "an agent that has never seen the app" reading it cold mid-task (`:9`).
- Doctor exists because "A database health check can pass while its init scripts are still running" (`:27`).
- The generator proves its own output and confirms "the evidence still exists at the named location" (`:40`); a cleanup that eats the proof fails the step.
- The maintainer holds "evidence captured so far survives every cleanup", fences edits to the skill directory, and caps output at one PR (`maintain-verification-skill:21,33,37`).

**interrogate**
- Falsifiability first: "Prove each finding with a run against the real code… Leave out anything you did not run" (`:19`).
- Verification reruns the adversary's own command (`:23`); "No findings is a valid result."
- It keeps every verified finding, because "Adversaries find different failures" (`:25`): the inverse of arena's base selection.

**blast-radius**
- Anti-writeup: "A blast-radius writeup that sounds right is worthless" (`:17`), and "Listing the callers is not the job" (`:13`).
- Its device is a 5-rung ladder from "You said so. Worthless on its own" to "You reproduced it in the running app", with "say where it stopped" (`:21-27`).
- It concentrates on one fact: "Most changes that look risky are safe because of a single fact" (`:34`).

**show-me-your-work**
- Six TSV columns, evidence "a pointer, not prose" (`:21`), append-only (`:52`); a `start` row protocol keeps concurrent runs honest (`:42`).
- An end-of-run audit walks the log against the transcript, correcting "the log, not the story" (`:63`).
- Then cross-model review, because "Self-review is not a substitute" (`:67`); `scripts/log.sh` also blocks spreadsheet formula injection (`:32-39`).

**unslop / no-comments**
- unslop's ids are an API: "Rule numbers are stable ids that other skills cite. A removed rule leaves a gap" (`:11`); the rules are mechanical, not "be clear".
- `no-comments` delegates to a read-only persona and rejects "flags that treat kept intentional code as guilty" (`:20`).
- Constraint comments get an encoding offer (type, test, lint), then are deleted either way (`:23`).

**tdd**
- Defined by its off-switch: use "only when… the bug has an obvious cheap local test target" (`:3`).
- "Prefer no new test over a bad test" (`:26`), with six named failure modes.
- Failing-before is mandatory: "If it passes or fails for an unrelated reason, correct the test" (`:18`).

**how / why / teach / recall**
- `how` spawns exactly one read-only subagent and presents its output with "Light edits… Do not substantially rewrite it" (`:19`).
- `why` answers "from the record, not the code", marks inferences, treats silence as an answer (`:9`); `teach` keeps its hedges because "its hedges are findings, not style" (`:11`).
- `recall` mandates the shared-record sweep, "the default, not a judgment call" (`:20`), and caps output at 5 bullets, 5 problems, one next move.

**arena / swarm / figure-it-out**
- `arena`: rubric first (`:16`), cross-judge "never from the parent's vendor" (`:28`), convergence means "ship the consensus shape" (`:40`).
- `swarm`: race or partition with the rule "declared up front" (`:21`), and "A gap does not count as a pass" (`:37`).
- `figure-it-out`: "Rigor is gates and artifacts, not 'try harder'" (`:21`).

## 4. Evidence patterns

1. **Falsification gates.** Verification skills want a check you have *seen fail*: "A check that you have never seen fail proves nothing" (`create-formal-verification-skill:24`), repeated in the maintainer (`:41`) and `correct` (`:26`). Inconclusive is never a pass (`figure-it-out:42`).
2. **Run it, don't argue it.** `blast-radius` demands a script that "calls the real code and fails loud if you're wrong" (`:29`); `interrogate` drops any finding without a command and output; `tdd` requires the failing-before run.
3. **Judging asymmetry.** Reviewers are never the author: another vendor's model for arena's judge and the trail review, a persona that didn't write the comments, one source reader per feature file.

Context economy comes from three moves: the description carries the trigger so the body never repeats it; support material moves to `references/` (5 of 34 skills bundle any); bulk goes to subagents where "The raw transcripts stay in the subagents. The main thread gets only their findings" (`recall:19`).

## 5. Weaknesses

- **Cursor-coupled.** 11 of 34 name Cursor primitives: `AskQuestion`, `SendToUser` secret cards, `environment: "cloud"`, `~/.cursor/rules/`. `poteto-help` admits the cost: "most workflow skills… spawn Cursor subagents… so those parts may not work there" (`:48`).
- **Hardcoded, stale model slugs.** `arena` bakes in `claude-fable-5-2-high`, `claude-opus-5-5-high-fast`, `gemini-4-neon-xhigh` plus a fallback (`:17`). Elsewhere the panel degrades to "use the nearest valid slug and say so".
- **A dead frontmatter field.** `typescript-best-practices` declares `paths: ["**/*.ts"]` *and* `disable-model-invocation: true` (`:4-5`), so path activation never fires; `docs/guide/05-build-and-clean.md:55` confirms it "doesn't load on its own".
- **Context bloat at both ends.** `statechart/SKILL.md` is 2,189 words of manual plus 4.5 MB of toolchain that ships whether or not you model-check. `poteto-help` is 163 lines of routing table over 34 hand-invoked commands, a table that rots on every rename.
- **Vague or unenforceable.** `bro` (7 lines) and `in-your-own-words` (7) are prompt fragments wearing frontmatter: no gate, no artifact, nothing testable. `make-bot-ui` is 115 lines of one vendor's UI clicks and a `sudo` Tailscale install.
- **Taste dressed as rigor.** `unslop` works only if the model spots its own tells; `no-comments` leans on a "deranged comment-hater" persona whose keep/kill line ("Surprises in our own code are meat") is preference, not a check.
- **The longest skills are easiest to skim.** `statechart`'s soundness rules and `maintain-verification-skill`'s three invariants are 100-word blocks a model can skip. The design compensates with exit codes and artifacts where it can, and exhortation where it cannot.
