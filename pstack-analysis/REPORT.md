# pstack 源码分析报告

- **拉取对象**：[cursor/plugins](https://github.com/cursor/plugins) 仓库中的 `pstack/`（Cursor 官方插件市场仓库，20,860 stars，2026-12-01 最后推送）
- **版本 / 许可**：pstack `0.15.50`，MIT，作者 Lauren Tan（poteto，Cursor，React Compiler 核心成员）
- **本地源码**：`pstack-src/pstack/`（canonical）+ `pstack-src/harness/pstack/claude-code/`（生成的 Claude Code 移植版）
- **分析日期**：2026-12-02；本文所有行号相对 `pstack-src/pstack/`
- **深挖附件**：`01-core-workflow.md`（核心机制）、`02-skills-catalog.md`（技能目录）、`03-philosophy.md`（哲学与监督模型）、`04-packaging-and-ports.md`（打包与移植）、`00-facts.md`（数据快照）

> 说明：这里分析的 pstack 是"给 AI 编码代理装的资深工程师工作方式"（59 个 skill 的插件），不是 Linux 上那个打印进程栈的 C++ `pstack`。两者的 GitHub 同名仓库很多，本文以 `cursor/plugins` 内的官方版本为准。

---

## 0. TL;DR

1. **它不是框架，是一套"用 markdown 写的操作系统"**。没有 router、没有状态机、没有 schema，唯一的"运行时"是模型本身；整个仓库 642 个文件里 159 个是 markdown（约 7.6 万词），真正的代码只有 2.2 万行 TypeScript，且集中在 `statechart` 一个技能里。
2. **核心是一个 110 行的调度技能**：`/poteto-mode` 把任务匹配到 22 个 playbook 之一，把步骤拷进 todo，再按步骤调用 59 个技能。它不自己写代码，负责"选剧本 + 派活 + 验收"。
3. **59 个技能分三层**：1 个入口（poteto-mode）+ 34 个可调用技能（33 个只能人工 `/` 触发）+ 24 个一行一条的"原则"技能。原则不是装饰，是可被点名引用的"压缩句柄"。
4. **最有价值的设计是"证据门"**：每个 playbook 有明确的验收 predicate，验证者永远不是作者，verdict 按 `patch-id` 作用域，CI 绿和 bot 点赞都不算 verdict。
5. **最有野心的工程是 `statechart`**：把 TLA+ / Lean 4 模型检查 + 反例最短路径 + Mermaid 图做成真工具链（4.5 MB、1.8 万行 TS、带测试语料），不是提示词。
6. **最值得学的产品化技巧是"移植用文档注入"**：Claude Code 版 90% 是原样复制，只给 22 个提到 Cursor 原语的 `SKILL.md` 插一段"先读适配表"，适配表 68 行。移植成本被压到极限。
7. **哲学上它是"验证即吞吐杠杆"**：不是"AI 代码差所以加规则"，而是"生成便宜、信任昂贵，所以让代理能自证，你才敢并行"。
8. **最大软肋**：整套 gate 是自证 + 人判断，没有机械化检查；弱模型会把"引用原则"表演成流畅的空话，且没有证据表明它真能提升产出（无 outcome 数据、无成本模型）。
9. **Cursor 耦合真实存在**：12/34 个技能直接引用 `AskQuestion`、cloud agent、`~/.cursor/rules/` 等原语；但 90% 的 markdown 是可移植的工程方法。
10. **对 DSH 用户**：`skills/<name>/SKILL.md` 的目录形状基本可直接作为自定义技能根；agent 类型 / 模型角色 / 市场分发需要换成本地机制；`statechart` 和一套"验证技能生成器"是最值得先搬的两块。

---

## 1. 它是什么：一个插件，而非一个项目

pstack 是 Cursor 官方插件市场仓库 `cursor/plugins` 里的一个插件目录。它自己没有独立仓库，也几乎没有构建产物，分发就是"这个目录"。仓库根 README 说得很直白：这是我的工作方式，你 fork 它、改它、变成你的（`README.md:275`）。

**规模数据（实测）**

| 维度 | 数量 |
|---|---|
| 规范源文件（canonical） | 642 个文件，20 MB |
| markdown | 159 个文件，约 76,500 词 |
| 顶层技能（`skills/*/SKILL.md`） | **59**（24 个原则 + 34 个技能 + poteto-mode） |
| 只能人工触发的技能（`disable-model-invocation: true`） | 58 / 59（唯一例外是 `setup-pstack`） |
| poteto-mode 的 playbook | **22** 个，320 行 / 7,926 词 |
| 子代理（`agents/`） | 2 个：`poteto-agent`、`comment-sicko` |
| TypeScript / JS 代码 | 约 21,968 行（其中 statechart 18,091 行） |
| 形式化验证语料 | 39 个 `.tla`、11 个 `.lean`、55 个 `.mmd` 金样文件 |
| 指南 | `docs/guide/` 10 篇 + README |
| Claude Code 移植版 | 628 个文件 / 148 个 md；133 个技能文件中只有 22 个与母版不同 |

**安装方式**

```bash
# Cursor
/add-plugin pstack
# Claude Code
/plugin marketplace add cursor/plugins
/plugin install pstack@cursor-plugins
```

两个 manifest 值得注意：`pstack/plugin.json` 只声明身份信息（`$schema` 指向 agent-plugins.org 1.0.0，但 schema 在这里只是个标签）；真正让目录成为插件的是 `pstack/.cursor-plugin/plugin.json`，它只加了两行路径指针：

```json
"skills": "./skills/",
"agents": "./agents/"
```

也就是说：**插件的全部声明面就是两个目录指针**，其余全是 markdown 约定。

---

## 2. 源码结构地图

```
pstack/
├── plugin.json               # 中立 manifest（只有元数据）
├── .cursor-plugin/plugin.json# 实际生效的 Cursor manifest（skills/agents 指针）
├── README.md                 # 291 行，产品说明书 + 方法论宣言
├── agents/                   # 2 个子代理人格
│   ├── poteto-agent.md       #   默认委派代理（读全 poteto-mode 才能干活）
│   └── comment-sicko.md      #   只读的"注释仇恨者"审稿人格
├── skills/                   # 59 个技能，每个一个目录
│   ├── poteto-mode/          #   入口：SKILL.md(110行) + worker.md + 22 playbooks + scripts/
│   ├── principle-*/          #   24 个原则技能，每个 9-21 行
│   ├── statechart/           #   唯一的重工具链：TLA+/Lean → Mermaid
│   └── ...                   #   其余 32 个可调用技能
├── docs/
│   ├── guide/                # 10 篇用户指南（从 setup 到 overnight）
│   └── harness/claude-code.md# 68 行移植适配表（Claude Code 版靠它工作）
├── automations/benny/        # 休眠的 Slack 报障→修复自动化包（不注册为技能）
└── assets/logo.png
```

几个反直觉的发现：

- **最"重"的不是代码，是规矩**。`skills/poteto-mode/` 加上 playbook 只有约 700 行，但 `statechart/` 一个技能就有 4.5 MB、498 个文件。
- **技能即包**。每个技能目录是自包含的：`SKILL.md` + 可选 `references/` + 可选 `scripts/`。只有 5/34 个技能带了 `references/`，说明作者刻意控制上下文体积。
- **可执行件极少**：`poteto-mode/scripts/watch-pr`（PR 看板轮询 CLI）、`worktree-audit.sh`、`statechart/scripts/*`。其余全是"让模型读的文本"。

---

## 3. 核心机制：/poteto-mode 如何工作

### 3.1 110 行调度器

`skills/poteto-mode/SKILL.md` 是整套系统的中枢，结构非常清楚：

| 段 | 行 | 内容 |
|---|---|---|
| frontmatter | 1-7 | `disable-model-invocation: true`（只能人触发）、`icon: crown` |
| Non-negotiables | 13-29 | 11 条"触发条件 → 动作"映射（先复述目标、子代理必读 worker.md、可实验的分叉先原型后问人、按数据形状先命名、PR 状态走 Babysit……） |
| Principles | 31-72 | 24 条原则的内联索引（Core 10 / Architecture 6 / Verification 5 / Delegation 2 / Meta 1） |
| Autonomy | 74-82 | 可逆操作直接做；不可逆写入必须暂停；"我要睡了"是会话级覆盖 |
| Subagents | 84-100 | 子代理类型、模型角色、fresh subagent 默认、评审者异源 |
| Writing the reply | 102-104 | 短句、无长破折号、每个论断带证据标签（measured / inferred / guess） |
| Playbooks | 106-110 | 任务 → 22 个剧本之一；不匹配则走 `figure-it-out` |

最锋利的一句在 104 行：**"Never hand the human a check you could run."**（永远不要把你自己能跑的检查丢给人）。这几乎是整个产品的 slogan。

### 3.2 路由不是分类器

路由逻辑是"任务形状判断"，判据写在指南里而不是代码里（`docs/guide/02-poteto-mode.md:9-26`）：

- 只读问题 → investigation
- 缺陷 → bug fix
- 新行为 → feature
- 只改结构 → refactoring
- 测量到的慢 → perf issue
- 大、跨切面、无人值守、或都不匹配 → `figure-it-out`（临时设计一套可审计的 phase 列表）

一个细节：playbook 的步骤会被**逐字拷进 todo 列表**（`SKILL.md:108`），指南把"todo 被填满"当作路由正确的可见证据。这是把"计划"外化成用户可监督的 UI，而不是藏在模型脑子里。

### 3.3 22 个 playbook：统一骨架

320 行、平均 14 行一个，骨架高度一致：

```
加粗的所有权声明 → 3-8 个编号步骤 → 把实现派给子代理 → 验证 → **Reply:** 契约
```

按意图分六组：

| 意图 | playbook | 交付物 |
|---|---|---|
| 理解 | investigation, session-pickup, runtime/trace-forensics | 带引用的解释、诊断、续跑点 |
| 设计 | prototype, multi-phase-plan | 一个决策 + 丢弃型代码，或计划文件 |
| 构建 | feature, refactoring, bug-fix, visual-parity, authoring-a-skill | 一个"行为被证明改变或保持"的 diff |
| 度量 | perf-issue, hillclimb, eval | 前后数字 / `decision.tsv` / 盲测结论 |
| 交付 | opening-a-pr, babysit, shipping | 40 行 PR body / merge-ready / 已合并 |
| 运行 | autonomous-run, autopilot-full, autopilot-stack, pause-safely, worktree-cleanup | 退出 predicate / 运行态 / 回收磁盘 |

**证据门是真正的重量所在**，几个例子：

- Bug fix：「"Belt-and-suspenders that might help" 是假设，不是修复。**它不上线**。必须在匹配的界面上复现，二分定位，wrong-surface 或 inconclusive 一律算 fail」（`playbooks/bug-fix.md:5-10`）。
- Refactoring：先钉住契约，「type check 和 lint 不是 pin」，只有读者负担确实下降才 ship，否则回滚（`refactoring.md:7,13`）。
- Visual parity：**「No baseline, no parity claim」**，并禁止改 baseline 来凑（`visual-parity.md:5-6`）。
- Hillclimb：停止条件 = 目标 + 最少尝试次数，防止一次侥幸就收工；改动前先冻结 harness（`hillclimb.md:7-8`）。
- Feature：委派是强制的，「没有 skip-with-reason 逃生门，Laziness Protocol 不能覆盖它」（`feature.md:12`）。

### 3.4 多代理：作者 ≠ 验证者

这是 pstack 最硬的设计，值得单独拎出来。

- 子代理类型只有两个：`poteto-agent`（默认委派，`model: claude-opus-5-5-xhigh-fast`，后台运行，**必须先读完整 poteto-mode**）和 `comment-sicko`（只读注释评审）。
- `worker.md`（11 行）是给委派代理的"操作员守则"：不加码、不向人提问、可逆决定自己拍、PR 一律 ready for review、PR body 最多 40 行且固定 6 个 `##` 段。
- 模型角色由 `/setup-pstack` 写进 `~/.cursor/rules/pstack-models.mdc`，默认：代码/文案/判断用 opus 5.5 xhigh-fast；琐碎编辑用 high；评审面板 = fable 5.2 / opus 5.5 / gemini 4 neon 各一席；**任何角色不超过 xhigh**；**验证永远比写代码低一档**（`SKILL.md:96`）。
- Shipping 的验收规则：「只有**没写这段代码的代理**给出的 verdict 才算数」，CI 绿和 bot 批准都不算（`playbooks/shipping.md:5`）；verdict 按 `patch-id` 作用域，rebase 后 patch 不变则沿用旧 verdict，patch 变了就重验（`shipping.md:7`）。
- 子代理默认 **fresh**，只有"状态搬迁成本高"（checkout、未提交改动、还在跑的进程）才 resume（`SKILL.md:100`）。

---

## 4. 设计哲学：验证是吞吐杠杆

`README.md:5-9` 的论证链条很短：

> "there's a growing sense that ai writes too much slop code. i agree... throughput without quality is not a goal i aspire to. **if you want to go fast, go deep first.**"
>
> "the goal is not to maximize loc, in fact it's the opposite."
>
> "**pstack gives you fearless parallelism.** when you can go deep on one agent and trust it to write good, verifiable code, you can truly parallelize with confidence."

它把瓶颈定位在验证而不是生成：「Verification is the slowest step in most agent work, because it's the step that usually waits on a human. Make the agent able to do it, and you stop being the bottleneck.」（`docs/guide/06-verify-and-ship.md:5`）。于是质量不是速度的税，而是速度的前提。

### 4.1 24 条原则 = 检索单元 + 压缩句柄

每条 9-21 行，规则被拆到两个字段：`description:` 放**触发条件**，正文放**决策规则**。这是典型的检索工程：模型按场景加载一条规则，而不是读一份风格指南。

- Core（10）：Laziness Protocol、Foundational Thinking、Redesign from First Principles、Attack the Premise、Subtract Before You Add、Minimize Reader Load、Outcome-Oriented Execution、Experience First、Exhaust the Design Space、Build the Lever
- Architecture（6）：Model the Domain、Boundary Discipline、Type System Discipline、Make Operations Idempotent、Migrate Callers Then Delete Legacy APIs、Separate Before Serializing Shared State
- Verification（5）：Prove It Works、Fix Root Causes、Sequence Verifiable Units、Test Behavior Not Implementation、Explain the Number
- Delegation（2）：Guard the Context Window、Never Block on the Human
- Meta（1）：Encode Lessons in Structure

**真正的执行机制不是"遵守原则"，而是"引用制度"**：`poteto-mode` 要求每个被应用的原则都要说出它改变了哪个具体决策，且只能引用本次会话读过的 leaf（`skills/poteto-mode/SKILL.md:15`）。指南把它变成一句可审计的判据：

> "A principle citation with no decision behind it means the agent named the rule without applying it."（`docs/guide/08-principles.md:27`）

另一半是**用名字当句柄**：「You don't invoke principles. You use their names to steer.」用户说一句 "use subtract before you add. delete the obsolete adapters first"，就等价于注入一整段规则（`08-principles.md:5,12`）。这是把资深工程师的隐性判断变成可复用的词汇表。

### 4.2 监督模型：先挣信任，再放无人值守

- **权限二分**：可逆操作（改代码、提交、更新工单）直接做；不可逆写入（force-push 共享分支、部署、删数据、给客户发消息）必须暂停（`SKILL.md:76-78`）。
- **loop 上线前的四条门槛**：你亲手做过一遍 / 代理有你的工具和信号 / 每个阶段都能拉闸 / 反复出现的失败已经变成检查（`docs/guide/07-overnight.md:16`）。
- **过夜契约**：会话覆盖（"我要睡了"= 停止提问）+ 可检查的完成条件 + 隔离 worktree + 预答的权限 + 逃生口（`07-overnight.md:22-36`）。
- **晨间审计**：`decisions.tsv` 记录时间/阶段/决策/理由/证据指针/结果，由一个**不同模型家族**的评审者读日志并追加 "Attention" 段；「你审计的是决策，不是重读整晚」（`07-overnight.md:68`）。这让监督从"读代码"变成"抽样结构化轨迹"。

---

## 5. 值得偷的 10 个工程设计

1. **description = 触发器**。技能描述写成用户会说的原话（`"Use for \"interrogate\", \"adversarial review\""`），body 不再重复触发场景，省上下文。
2. **原则引用制度**（cite + decision）：一个几乎零成本、人可检查的软 gate，专门治"看起来在做、其实没做"。
3. **项目级验证技能生成器**（`create-verification-skill` / `maintain-verification-skill`）：为"从没见过这个 app 的代理"写一份本地控制技能，要求"生成的技能没被执行过就只是草稿"，并要求证据在清理后仍然存在。
4. **statechart 真工具链**：TLC 跑 TLA+、Lean 4 出证明树、输出 Mermaid + 每条违规规则的最短路径，还把"view 模块不许隐藏 sorry / 失败步骤"写成 soundness 规则；最后要求"把 bug 路径拿回真实代码复现，复现不了就说明模型错了"。
5. **决策 TSV + 跨模型晨审**（show-me-your-work）：证据是"指针不是散文"，append-only，并发运行有 `start` 行协议，还防了表格公式注入。
6. **并行三件套的分工**：`arena`（同一任务 N 个候选，选一个再嫁接优点，评审者不能来自母模型厂商）、`swarm`（不同切片/竞速 N 个 worker，一个汇总报告）、`interrogate`（多模型对抗审，只保留跑出来的 finding）。
7. **blast-radius 的五级证明阶梯**：从"你说过"到"我在运行中的 app 复现了"，要求明确停在哪一级；核心信念是"大多数看起来危险的改动是安全的，因为**某一个事实**"。
8. **unslop 的规则 ID 是 API**：「规则编号是稳定 ID，其他技能会引用；删掉一条会留下空洞」。
9. **playbook 的 Reply 契约**：每个剧本结尾规定必须交付什么证据（逐字粘贴 failing-then-passing 输出、baseline/delta/artifact 路径、decision.tsv 路径），把"完成"变成产物。
10. **移植用文档注入**：22 个提到 Cursor 原语的技能，只在第 11 行插一句"在 Claude Code 先读适配表"，其余 90% 原样复制；适配表是一张 68 行的名字映射表。移植成本 ≈ 一张表。

---

## 6. 批判性评估

### 6.1 真强项

- **把"资深工程师的隐性习惯"工程化成可加载、可引用、可审计的单元**，而不只是写一篇 prompt。
- **评审不对称 + patch-id 作用域 + fresh subagent** 这一套，是我见过对"AI 自审不可信"最具体的工程回答。
- **交付物契约**极强：大多数技能都规定了产物和证据形态，减少了"看起来完成了"的空间。
- **移植策略克制**：不为跨宿主重写内容，只注入适配层。

### 6.2 弱点与矛盾（按严重度）

1. **Gate 本质是自证 + 人判断**。引用制度只检查"有没有说"，不检查"说得对不对"；弱模型能产出"引用了原则但没有决策"的流畅报告，而这正是指南自己点名的失败模式（`08-principles.md:27`），却没有任何机械检测。压缩后的原则（如 "Explain the Number"）默认读者知道什么是 limiter。
2. **权限靠自然语言放宽**。"im going to bed is a session override"（`07-overnight.md:31`）→ 代理不再提问。没有能力边界、没有过期时间、除 transcript 外没有记录。这是整套自治模型里最薄的接缝。
3. **重复文本导致漂移**：暂停权限列表在 4 处出现且措辞不一致（`SKILL.md:78`、`worker.md:7`、`autonomous-run.md:9`、`pause-safely.md:3`）；模型 slug 在 6 个地方硬编码，靠"Task 拒绝 slug 时回退"在运行时打补丁。这与它自己的 "Encode Lessons in Structure" 原则直接冲突。
4. **"24 条完整规则"名不副实**：至少 2 条正文是残句（`principle-exhaust-the-design-space` 只有一句没有先行词的话；`principle-guard-the-context-window` 的 Pattern 段只有一条），真正可执行的内容在 frontmatter 的触发条件里。
5. **唯一自动触发钩子是坏的**：`typescript-best-practices` 同时声明 `paths: ["**/*.ts"]` 和 `disable-model-invocation: true`，路径触发永远不生效，指南自己也承认"它不会自己加载"。
6. **Cursor 耦合**：12/34 技能直接引用 `AskQuestion`、`environment: "cloud"`、`~/.cursor/rules/` 等；`poteto-help` 自己承认换宿主时这些部分"可能不工作"。
7. **无实证**：README 的唯一证据是"这是我在 Cursor 每天用的技能"；有 `/eval` 技能来测技能改动，但仓库没有任何产出质量/成本数据。指南只承认"pstack 会在子代理和评审面板上多花 token，这就是严谨的代价"。
8. **自相矛盾**：`README.md:271` 说 "i don't believe in planning. the best spec is code"，但设计章有 `/architect`、`/arena`、原型、multi-phase plan——把 planning 改名成 design 可以说得通，但论证是滑过去的；`build-the-lever`（造工具）与 `laziness-protocol`（更少行）只靠未定义的 "trivial" 调和。
9. **面向单一操作者**：一人、一仓、一 chat；没有团队/组织尺度，没有 reviewer 带宽、ownership、人类分歧的处理；greenfield 假设贯穿架构原则（可以重塑系统），legacy 场景只有一句"没有外部用户依赖向后兼容"的例外条款。

### 6.3 谁适合用

- **适合**：有判断力的资深工程师，能一眼看出"引用但没有决策"的空话；愿意为验证多花 token；已经在用 Cursor/Claude Code 的并行代理。
- **不适合**：新手（会把形式当能力，学走腔调学不走判断）；需要团队协作规范的场景；对成本敏感、任务简单的场景（59 个技能里 58 个人工触发，记不住就等于没有，只能靠 `poteto-help` 那张会腐烂的路由表）。

---

## 7. 如果要移植到 DSH / 自己的 agent 栈

**能直接搬的**

- `skills/<name>/SKILL.md` 的目录形状与 DSH 的技能包约定一致，可作为自定义技能根挂载；`references/`、`scripts/` 不参与热重载，跟着技能走。
- `disable-model-invocation: true` 的语义（只能人工 `/` 触发）对应 DSH 的"用户可调用、模型不可自动调用"。
- 全部 24 条原则 + 22 个 playbook 是纯工程方法，换模型不需要改一个字。
- `statechart` 的 TS 工具链是独立可执行件（Node/Bun/Deno 均可），可直接跑。

**要适配的**

- `poteto-agent` / `comment-sicko` 是 Cursor 的子代理**类型**；DSH 侧对应的是 agent preset / 子代理工具配置，人格与工具集用组合表达。
- 模型角色文件（`~/.cursor/rules/pstack-models.mdc`）要换成本地模型选择配置；Cursor 的 slug（`claude-opus-5-5-xhigh-fast`、`gemini-4-neon-xhigh`）在别处不存在。
- `/add-plugin` + `marketplace.json` 的市场分发没有对应物；DSH 侧是 bundle/插件包，走本地安装。
- "命令"在 pstack 里是技能，在 DSH 里若需要 handler/附件就得写代码。

**根本搬不动的**：`.cursor-plugin/` 布局、`pstack:` 命名空间、cloud agent、Bugbot、Slack Automations、`~/.cursor/plugins/` 缓存路径。

**建议的最小落地顺序**

1. 先只搬 `/poteto-mode` + `worker.md` + 6 个 playbook（investigation / bug-fix / feature / refactoring / opening-a-pr / autonomous-run），验证"路由 + 证据门"是否真的改变产出。
2. 再加 24 条原则 + 引用制度（这是唯一几乎零成本的软 gate）。
3. 然后搬 `create-verification-skill`（项目级验证技能），这是"让代理自证"的关键齿轮。
4. `statechart` 单独评估：它能带来的确定性最高，但 4.5 MB 工具链和 TLA+/Lean 学习曲线也是最高的。
5. 最后再考虑并行三件套和 overnight/autopilot；没有前面几层，并行只会更快地产生未经验证的代码。

---

## 8. 附：如何自己复现这次拉取

```bash
# git clone 在当前离线网络下报 HTTP2 framing error，改用 codeload tarball
curl -L --http1.1 -o pstack.tar.gz \
  "https://codeload.github.com/cursor/plugins/tar.gz/refs/heads/main"
tar xzf pstack.tar.gz
# 规范源在 plugins-main/pstack/，Claude Code 移植版在 plugins-main/harness/pstack/claude-code/
```

**附件索引**

- `00-facts.md` — 版本、stars、计数、目录树快照
- `01-core-workflow.md` — poteto-mode 三层结构、22 playbook 骨架与 gate、模型角色、自治边界、Reply 契约
- `02-skills-catalog.md` — 34 个技能全表 + 9 组深挖 + 证据模式 + 7 条弱点
- `03-philosophy.md` — 论点、24 原则分组、引用/steering 机制、监督理论、批判
- `04-packaging-and-ports.md` — 双 manifest、Claude Code 移植 diff、生成器/CI、benny 自动化、DSH 可移植性

**一句话结论**：pstack 的价值不在 59 个技能，而在三件事——**把"完成"定义成可复跑的产物**、**让验证者永远不是作者**、**用可引用的名字把隐性判断变成可操作的词汇**。其余都是这三件事的展开；而它最大的风险，也恰好是这三件事在弱模型手里会退化成仪式。
