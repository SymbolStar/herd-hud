# The core engine: /poteto-mode as a dispatcher over 22 playbooks

pstack ships no orchestrator. The core engine is a 110-line markdown skill plus 22 step lists, and the model reading them is the runtime. `/poteto-mode` picks one playbook per task, copies its steps into the todo tool, and calls 24 one-rule principle skills and 35 supporting skills by name as steps fire. Paths are relative to `pstack/`; `SKILL.md` means `skills/poteto-mode/SKILL.md`, and `<name>.md` means `skills/poteto-mode/playbooks/<name>.md`.

## Routing and rules

Frontmatter sets `disable-model-invocation: true`, `icon: crown` (`skills/poteto-mode/SKILL.md:1-7`), so the skill never self-triggers. It attaches per message with Enter, or persists as a Custom Mode with Option+Enter (`skills/poteto-help/SKILL.md:56-58`).

The body has three layers. **Principles**: 24 entries in five groups, Core (10), Architecture (6), Verification (5), Delegation (2), Meta (1), each a trigger plus a leaf skill (`SKILL.md:31-72`). The citation rule is strict: name each principle that shaped a decision and the choice it changed, and cite only leaves read this session (`:15`).

**Non-negotiables**: 11 triggers mapping a situation to an action (`:17-29`). Restate the goal and the smallest change that meets it before proceeding (`:19`). Open every subagent kickoff with `Read <path>/worker.md before anything else.` (`:20`). Prototype a fork instead of asking (`:21`). Name the data shape before code, then route a function boundary to `architect`, fan-out to `swarm`, a bakeoff to `arena`, a contested design to `interrogate` (`:22`). Prose routes to `unslop`, `/deslop` runs before commit, `no-comments` before review, `benchmark-checklist` for any number you measured, Babysit for PR status, Shipping for landing a stack (`:23-27`).

**Routing** is a task-shape judgement, not a classifier. Read-only question to Investigation, defect to Bug fix, new behavior to Feature, structure-only to Refactoring, measured slowness to Perf issue (`docs/guide/02-poteto-mode.md:9-26`). Large, cross-cutting, unattended, or unmatched work goes to **figure-it-out**, which designs a bespoke phase list (`SKILL.md:108`; `skills/figure-it-out/SKILL.md:9`). Users can name a playbook in prose; "new task" forces a re-match (`docs/guide/02-poteto-mode.md:111`).

**Todos**: steps are copied verbatim, not paraphrased (`SKILL.md:108`), and the guide says the filled list proves routing; watch it fill with the Bug fix steps (`:38`). Playbooks add structural todos: Feature writes the throughput checkpoint as four items, keeping inapplicable ones as `n/a: <reason>` (`feature.md:7-11`).

## The 22 playbooks

| Intent | Playbooks | Artifact |
|---|---|---|
| Understand | investigation, runtime-forensics, trace-forensics, session-pickup | cited explanation, diagnosis, resume point |
| Design | prototype, multi-phase-plan | a decision plus throwaway code, or a plan file |
| Build | feature, refactoring, bug-fix, visual-parity, authoring-a-skill | a diff with proven behavior change or hold |
| Measure | perf-issue, hillclimb, eval | before/after numbers, `decision.tsv`, blinded verdict |
| Ship | opening-a-pr, babysit, shipping | 40-line PR body, merge-ready, merged run |
| Run | autonomous-run, autopilot-full, autopilot-stack, pause-safely, worktree-cleanup | exit predicate met, run state, disk reclaimed |

The skeleton is uniform: a bold ownership line naming the task and the plan-review-verify duty (`bug-fix.md:3`), 3-8 numbered steps, delegation of typing to a subagent, verification, and a `**Reply:**` line naming required artifacts. Seven end with **Opening a PR** (`bug-fix.md:13`, `feature.md:17`, `perf-issue.md:21`, `hillclimb.md:19`, `refactoring.md:14`, `visual-parity.md:9`, `authoring-a-skill.md:8`), which declares itself invoked at the end of every other playbook (`opening-a-pr.md:3`).

Gates are conditions on evidence:

- Bug fix: "Belt-and-suspenders that 'might help' is a hypothesis, not a fix. It does not ship." Reproduce on the matching surface first, binary-search the cause, and treat wrong-surface or inconclusive as a fail (`bug-fix.md:5-10`).
- Refactoring: pin the contract first. "Type check and lint are not a pin." Ship only if reader load drops, else revert (`refactoring.md:7,13`).
- Visual parity: "No baseline, no parity claim", with anti-shortcut clauses against editing the baseline (`visual-parity.md:5-6`).
- Hillclimb: the stop predicate pairs a target with an attempt floor, and the harness freezes before any change (`hillclimb.md:7-8`).

Feature makes delegation mandatory, with no skip-with-reason escape and no Laziness Protocol override (`feature.md:12`). Artifacts are concrete: verbatim failing-then-passing output, a delta with artifact path, a gitignored `decision.tsv`, a plan with unit/live/perf checkboxes per PR (`multi-phase-plan.md:8`), and `PASS`/`PASS+NOTES`/`FAIL` posted on the PR (`shipping.md:5`).

## Subagent orchestration

Two agents ship. `poteto-agent` is the default delegate: `model: claude-opus-5-5-xhigh-fast`, `is_background: true`, and it must read the mode skill in full first (`agents/poteto-agent.md:1-10`). `comment-sicko` is a persona reviewer for `no-comments`, report-only, with a five-item keep-list and a `MUST KILL` flag (`agents/comment-sicko.md:8-32`; `skills/no-comments/SKILL.md:19`).

Spawns happen inside playbook steps, typed `poteto-agent` (`SKILL.md:86`). Routed skills override the type: `swarm` spawns `generalPurpose` cloud workers (`skills/swarm/SKILL.md:27`). Every Task call defaults to background execution, file pointers instead of inlined context, and an explicit per-role model (`SKILL.md:88`). Delegates exist to keep bulk out of the main thread and to separate authorship from review (`SKILL.md:67`; `feature.md:12`).

Roles live in `~/.cursor/rules/pstack-models.mdc`, written by `/setup-pstack`; its lines override both skill defaults and the models hardcoded in routed skills (`SKILL.md:88`; `skills/setup-pstack/SKILL.md:46-68`). Defaults: code, prose, judgment on `claude-opus-5-5-xhigh-fast`; trivial edits on `claude-opus-5-5-high-fast`; panels of one runner each on `claude-fable-5-2-high`, `claude-opus-5-5-high-fast`, `gemini-4-neon-xhigh` (`SKILL.md:90-92`). Budgets `large`/`medium`/`small` move each role's effort zero, one, or two steps down `xhigh > high > medium > low`; nothing exceeds `xhigh`, Opus always takes `-fast`, Fable and Gemini have no fast slug (`skills/setup-pstack/SKILL.md:32-40`). Verification always runs on `swarm workers`, one notch below the code model (`SKILL.md:96`). `inherit-parent` or `auto` omits `model` and spawns `generalPurpose` (`skills/setup-pstack/SKILL.md:40`). Fable outside a panel needs a named request or two failed Opus runs; difficulty alone never qualifies (`SKILL.md:94`). Fresh subagents are the default; resume only for state that is costly to move (`:100`).

Review is separated by construction. Shipping requires "Only a verdict from an agent that did not write the code counts", and green CI plus an approving bot are not verdicts (`shipping.md:5`). Verdicts are patch-scoped, so an unchanged `git patch-id` carries an old verdict and a changed patch does not (`shipping.md:7`). Autopilot-full swarms once at the code-ready head; a verdict is not clean without a live lane (`autopilot-full.md:14`).

## Autonomy and safety

The boundary is reversibility. Reversible work and external actions proceed without asking. Force-push to shared branches, deploys, data deletion, and customer messages pause (`SKILL.md:76-78`). The worker rule is harder: "Never call a tool that shows a person a question." Make any undoable choice, then report it; stop only for a deploy, deleted data, a shared-branch force-push, or a message outside the run (`skills/poteto-mode/worker.md:7`). Delegation says to proceed, present the result, and let the human course-correct (`SKILL.md:68`). Session overrides ("don't stop", "going to bed") extend the run (`:80`). Autonomous run forbids `AskQuestion` for reversible work (`autonomous-run.md:9`). Pause safely is explicit-only, so "keep going" is never a pause signal (`pause-safely.md:3`).

Hard prohibitions: Babysit never rebases, retargets, force-pushes, or merges; owner approval is a wait (`babysit.md:7,10`). Worktree cleanup pauses on uncommitted work and calls itself the one playbook that deletes user state with no code review (`worktree-cleanup.md:10`).

Done is a predicate. Autonomous run requires a checkable exit condition before the first iteration and never relaxes the predicate to declare victory; a plateau is not a stop (`autonomous-run.md:5,11`). Verification hits the real surface; anything unverifiable is reported inconclusive, not passed (`bug-fix.md:10`; `docs/guide/06-verify-and-ship.md:17`).

## Reply contract and style

Every playbook closes with a `**Reply:**` line, and the lines are artifact-forcing: root cause and the failing-then-passing repro output verbatim (`bug-fix.md:15`); baseline, post-fix, delta, artifact path (`perf-issue.md:25`); metric, iterations kept versus reverted, `decision.tsv` path, next idea (`hillclimb.md:21`).

Style is 34 numbered `unslop` rules (`skills/unslop/SKILL.md:13-40`) plus a local section: short declarative sentences, no long dash, no colon as a connector, lead with what changes for the user, label each claim measured, inferred, or guess (`SKILL.md:102-104`). One line is sharper. It tells the agent never to hand the human a check it could run (`:104`). `unslop` also bans em dashes and connector colons, AI vocabulary, and passive voice (`skills/unslop/SKILL.md:13-14,7,29`).

## Notable design choices / rough edges

- **The program is prose.** No router, no state machine, no schema; the only executables live in `skills/poteto-mode/scripts/` (`watch-pr`, `worktree-audit.sh`, `bootstrap.ts`); nothing enforces a gate.
- **Author separation is the central bet.** Every merge path needs a fresh non-author verifier, and verdicts are scoped by patch-id rather than commit or branch (`shipping.md:5-7`).
- **Autonomy text is duplicated.** The pause list appears four times with drifting wording (`SKILL.md:78`, `skills/poteto-mode/worker.md:7`, `autonomous-run.md:9`, `pause-safely.md:3`), which goes against the skill's own "Encode Lessons in Structure" rule (`SKILL.md:72`).
- **Fictional model names, copied widely.** `opus-5-5`, `fable-5-2`, and `gemini-4-neon` appear in the skill defaults, the setup rule, `skills/arena/SKILL.md:17,28`, and `skills/swarm/SKILL.md:27`; the slug-rejection fallback (`SKILL.md:96`) patches at runtime what is duplicated at rest.
- **A documented contradiction.** `generalPurpose` supposedly skips that read and drifts (`agents/poteto-agent.md:3`), yet `inherit-parent`/`auto` requires spawning exactly that (`SKILL.md:88`).
