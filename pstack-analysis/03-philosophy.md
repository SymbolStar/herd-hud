# pstack: The Engineering Philosophy

Scope: the 24 `principle-*` skills, `docs/guide/` (11 files), and `docs/harness/claude-code.md` in pstack v0.15.50. `file:line` refs are relative to `pstack-src/pstack/`. I read the leaf `SKILL.md` for every principle cited, per the repo's own rule (`skills/poteto-mode/SKILL.md:15`).

## 1. The thesis: verification is the throughput lever

pstack's claim is not "AI writes bad code, add rules." It is a claim about where the bottleneck sits: generation is cheap, trust is expensive, so the way to go faster is to make verification cheap enough that a human need not be the check.

> "there's a growing sense that ai writes too much slop code. i agree. i don't want to ship like a team of twenty slop artists. throughput without quality is not a goal i aspire to. if you want to go fast, go deep first." (`README.md:5`)

The inversion follows: "the goal is not to maximize loc, in fact it's the opposite" (`README.md:7`). The payoff is framed as permission, not productivity: "**pstack gives you fearless parallelism.** when you can go deep on one agent and trust it to write good, verifiable code, you can truly parallelize with confidence" (`README.md:9`). Quality is not the tax on speed; it is the precondition for it. The guide supplies the mechanism:

> "Verification is the slowest step in most agent work, because it's the step that usually waits on a human. Make the agent able to do it, and you stop being the bottleneck." (`docs/guide/06-verify-and-ship.md:5`)

Hence the user's contribution is a *finish condition*, not supervision: "You describe what you want and how you'll know it's done" (`docs/guide/README.md:3`). The overnight chapter states the epistemic contract plainly: "What makes that safe isn't hope. It's a checkable finish condition, an isolated worktree or cloud agent, and a decision log you audit in the morning" (`docs/guide/07-overnight.md:3`).

The anti-planning stance is consistent: "i don't believe in planning. the best spec is code" (`README.md:271`), because a plan is an unverified proxy. Throughput here is one operator's concurrency, never a team's.

## 2. The 24 principles, grouped

Shipped taxonomy: 10 core, 6 architecture, 5 verification, 2 delegation, 1 meta (`README.md:230-255`). Thematically:

**Subtraction and the smallest change** (`laziness-protocol`, `subtract-before-you-add`, `minimize-reader-load`, `foundational-thinking`). Deletion is the default. "Fewer lines beat 'elegant' boilerplate" (`skills/principle-laziness-protocol/SKILL.md:10`); "Leave the design slightly simpler and more capable behind the same or smaller surface than you found it" (`skills/principle-subtract-before-you-add/SKILL.md:11`).

**Structure as compressed judgment** (`model-the-domain`, `type-system-discipline`, `boundary-discipline`, `encode-lessons-in-structure`). Convert repeated reasoning into a shape the compiler enforces. "The right structure makes invalid states unrepresentable and deletes branches" (`skills/principle-model-the-domain/SKILL.md:9`). The meta-principle is the doctrine in one line: "If the fix is structural, only use the structural fix. The instruction is the symptom" (`skills/principle-encode-lessons-in-structure/SKILL.md:11`).

**Evidence and verification** (`prove-it-works`, `fix-root-causes`, `test-behavior-not-implementation`, `sequence-verifiable-units`, `explain-the-number`). Only the artifact counts. "Proxies (file mtimes, self-reports, cached output, 'it compiles') do not count" (`skills/principle-prove-it-works/SKILL.md:9`); "If the test still passes, it proves nothing" (`skills/principle-test-behavior-not-implementation/SKILL.md:13`).

**Premise and reframing** (`attack-the-premise`, `redesign-from-first-principles`, `outcome-oriented-execution`, `exhaust-the-design-space`). When a fix keeps failing, the model of the problem is the bug: "suspect the premise, not the fixes" (`skills/principle-attack-the-premise/SKILL.md:9`). `outcome-oriented-execution` is the most aggressive rule, licensing planned intermediate breakage to avoid compatibility debt (`:11-16`).

**Concurrency and state ownership** (`separate-before-serializing-shared-state`, `make-operations-idempotent`). Coordination is a last resort; partition and converge. "Two workers writing their own field into one `state.json` is still shared mutation"; "Instructions are not concurrency control" (`skills/principle-separate-before-serializing-shared-state/SKILL.md:9,11`). This pair underwrites "fearless parallelism."

**Product, context, delegation** (`experience-first`, `build-the-lever`, `guard-the-context-window`, `never-block-on-the-human`). The consumer of the work is the test of the work, and the main thread's scarce resource is attention. `build-the-lever` makes its own application falsifiable: "No script, codemod, generator, or delegate skill in the diff means you didn't apply it" (`skills/principle-build-the-lever/SKILL.md:13`).

## 3. From prose to procedure

These are not essays. Each file runs 9-21 lines and splits the rule across two fields: the `description:` frontmatter holds the *trigger* ("Apply when..."), the body holds the *decision rule*. That is retrieval engineering.

Several ship decision procedures rather than advice: two named boundary tests (`skills/principle-boundary-discipline/SKILL.md:11`); a crash-point counterfactual, "what happens if this runs twice? What if the previous run crashed at every possible point?" (`skills/principle-make-operations-idempotent/SKILL.md:15`); two imagined edits that grade a test (`skills/principle-test-behavior-not-implementation/SKILL.md:11-14`); and a hard stop, "Do not start the next fix before the premise is written down and tested" (`skills/principle-attack-the-premise/SKILL.md:15`).

The real gate is elsewhere: citation. `poteto-mode` requires "name each principle that shaped a decision and the specific choice it changed. Cite only principles whose leaf SKILL.md you read this session" (`skills/poteto-mode/SKILL.md:15`). The guide converts that into an audit heuristic: "A principle citation with no decision behind it means the agent named the rule without applying it" (`docs/guide/08-principles.md:27`). A cheap gate, checkable by a human who never read the code.

Steering is the other half. "You don't invoke principles. You use their names to steer. Each name points at a complete rule the agent has already read, so one phrase redirects the work more precisely than a paragraph of instructions" (`docs/guide/08-principles.md:5`). The examples are one line: "use subtract before you add. delete the obsolete adapters first" (`:12`). The name compresses a rule already in context; the human pays four words instead of a paragraph.

## 4. The supervision model

Permissions split two ways: irreversible actions require confirmation, reversible ones proceed. "Since code changes are reversible and reviewable, a wrong decision usually costs less than blocking" (`skills/principle-never-block-on-the-human/SKILL.md:9`). The irreversible list is concrete: "force-push, delete production data, send external messages" (`:13`). The agent is trusted to commit, not merely to edit.

Trust is sequenced, not assumed. Four preconditions gate the loop: you have done the task by hand, the agent has your tools, every stage can stop the line, and repeated failures have become checks. "Make the loop autonomous only after all four hold" (`docs/guide/07-overnight.md:16`). Setup states the theory of supervision in one sentence: "An agent that can check its own work keeps going until the check passes. An agent that can't hands every result back to you to check by hand" (`docs/guide/01-setup.md:39`). Supervision is what remains when verification cannot be delegated.

The overnight contract has four parts (`docs/guide/07-overnight.md:22-36`): a session override ("im going to bed" makes the agent stop asking), a finish condition ("done means zero old callers"), isolation (fresh worktree), a pre-answered permission ("don't ask me before committing"), and an escape hatch so the run stops at a genuine dead end rather than spending eight hours reinterpreting the goal.

The morning audit is the sharpest piece. The log records time, phase, decision, reason, evidence pointer, result; a reviewer on a different model family reads the trail and appends an Attention section. "You're auditing decisions, not re-reading the whole night" (`docs/guide/07-overnight.md:68`). Supervision becomes sampling of a structured trace. And the ceiling is explicit: "Never hand the human a check you could run" (`skills/poteto-mode/SKILL.md:104`). Human attention is reserved for judgment, the exact resource the design protects.

## 5. Critical assessment

**Novelty.** The content is largely canon: root-cause fixing, delete-before-add, behavior-over-implementation testing, illegal states unrepresentable, idempotency, boundary validation, YAGNI. Four packaging choices are new. (1) Principles are sized as *retrieval units* with trigger-in-frontmatter, so a model loads the applicable rule, not a style guide. (2) They have *names* usable as steering tokens, converting tacit seniority into vocabulary a user can invoke mid-run. (3) Application is occasionally *falsifiable* ("no script in the diff means you didn't apply it"). (4) The supervision protocol (finish condition, decision log, cross-model morning reviewer, Attention section) is a real contribution and has the least prior art.

**Contradictions.** The bad one: permission is widened by natural language. "im going to bed is a session override. The agent stops asking and keeps going" (`docs/guide/07-overnight.md:31`) has no capability boundary, no expiry, and no record but the transcript. Second, `build-the-lever` ("build the tool") opposes `laziness-protocol` ("fewer lines"), reconciled only by the undefined word "trivial." Third, "i don't believe in planning" (`README.md:271`) sits beside `/architect`, `/arena`, prototypes, and a multi-phase plan playbook; planning was renamed "design," defensible but evasive. Fourth, `migrate-callers-then-delete-legacy-apis` excludes its hardest case: "No external users depend on backward compatibility" (`skills/principle-migrate-callers-then-delete-legacy-apis/SKILL.md:12`).

**Risk with weaker models and non-senior users.** The gate is self-report plus human judgment, and both degrade together. A weaker model produces exactly the failure `08-principles.md:27` names: a citation with no decision behind it, in fluent prose, and nothing detects that mechanically. The principles are compressed to the edge of unexecutable without tacit knowledge ("Explain the Number" assumes you know what a limiter is; `attack-the-premise` is a research method). The fallback shifts the burden: "A confident reply without evidence is a warning sign" (`docs/guide/06-verify-and-ship.md:17`) only helps someone who can already tell evidence from confidence. And the product is one person's taste (`README.md:275`), so weaker adopters inherit the mannerisms without the judgment that made them correct.

**Missing.** Team and org scale: the unit is one operator, one repo, one chat. Review culture collapses to `/interrogate` panels and bot-comment triage (`docs/guide/06-verify-and-ship.md:144`), with no account of reviewer bandwidth, ownership, or human disagreement. Multi-repo work appears only as "a whole program" routed to `/figure-it-out` (`docs/guide/07-overnight.md:88`). Greenfield bias runs through the architecture principles, which assume you may reshape the system. And there is no evidence the philosophy works: `/eval` exists for skill changes (`docs/guide/09-make-it-yours.md:74-92`) but the guide ships no outcome data and no cost model beyond "pstack spends extra tokens on subagents and review panels. That's the price of the rigor" (`docs/guide/01-setup.md:47`). The one empirical claim, "the same skills i use every day" (`README.md:7`), appeals to the author's reputation.

**Audit note.** At least two principle bodies are fragments: `principle-exhaust-the-design-space` is a single sentence with no antecedent (`:9`), and `principle-guard-the-context-window` has a "Pattern:" section with one bullet (`:11-12`). The rule survives in the frontmatter description, which is what the model reads as a trigger, so "twenty-four complete rules" is uneven as shipped.
