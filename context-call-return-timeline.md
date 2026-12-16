# The call/return timeline: how `call()` landed as the `delegate` extension

> **Summary.** The commit-by-commit record of the second half of the primitives draft on pi's `me/context-call-return-tool` branch: after the `context` projection tool was finished and tagged, the deferred `call()` primitive landed not as a built-in runtime call but as an **example extension that hands a task to an in-process child session and returns only its final answer** — 17 commits, 2026-12-13 → 2026-12-16, plus the fork-hygiene commits that keep this fork's context code out of upstream files. The paper's recursion depth limit came back with it (`MAX_DEPTH = 3`, passed at the call, not as a model-facing parameter), and so did the question the comparison had declared moot: what tools a child is allowed to have.

*Jargon used across the six context documents is defined in [context-glossary.md](context-glossary.md).*

Companion to [context-tool-timeline.md](context-tool-timeline.md) (the projection half) and [context-primitives-vs-pi.md](context-primitives-vs-pi.md) (the paper-vs-pi audit). Implementation: `packages/coding-agent/examples/extensions/delegate/` (`index.ts` 886 lines at the branch tip, plus its own `README.md`), tests in `packages/coding-agent/test/delegate-extension.test.ts`, fork-only tool documentation in `packages/coding-agent/docs/psi-context.md`.

Repo: [boucaron/pi](https://github.com/boucaron/pi) (fork of earendil-works/pi), branch [`me/context-call-return-tool`](https://github.com/boucaron/pi/tree/me/context-call-return-tool), tip `f8c4d1a43` (2026-12-16), 44 commits ahead of `main`, all commits by Julien BOUCARON. The branch **carries every commit of `me/context-projection-tool`** — including the six post-tag commits recorded in [context-tool-timeline.md](context-tool-timeline.md) — so the tag [`context-projection-tool-2026-12`](https://github.com/boucaron/pi/tree/context-projection-tool-2026-12) (`c33becf9d`) marks the projection-only stage inside this branch's history.

## Timeline — the `delegate` extension

| Commit | Date | What it did | Size | Maps to |
|---|---|---|---|---|
| `2255abe30` | 2026-12-13 | The `delegate` example extension: `SessionManager.inMemory(cwd)` + `createAgentSession()` builds a **headless child session in the parent's own process** (no fork, no child OS process); the child starts from its system prompt plus the pushed instruction — never the parent's transcript — and only its final answer returns as the tool result. `task` + optional `expectation` (the return contract the caller states). Depth recorded in a module `WeakMap` keyed by session manager before `createAgentSession()`, `MAX_DEPTH = 3`, the fourth generation refuses with an `isError` result. | +520, 4 files | Paper §6–§10 (`call`), §7 (constructed child context), §14 (depth limit) |
| `b520e340d` | 2026-12-13 | The child's fresh runtime is told the parent's **registered providers** (custom providers, `llama.cpp`): a child built from builtin providers alone failed with "No API key found". Credentials still come from the agent dir's `auth.json`. | +70 | Q3–Q5 territory — what a child needs to run at all |
| `1be08aa13` | 2026-12-13 | Child activity in a **parent TUI widget** above the editor, from `onUpdate` deltas: display state only, nothing enters the parent transcript. | +190 | Paper §24–§25 (product surface) |
| `e1fb44513` | 2026-12-13 | The widget distinguishes `~ thinking`, `. <tool call>`, output tail, `v`/`x` outcome with duration, `> reply`, and a `turn 2` header on a second round. | +200 | Same |
| `28067c082` | 2026-12-13 | The child session is reachable by the **parent's user**: `/child` (steer a running child via `session.steer()`, or continue a finished one via `prompt()`), `/child-cancel`, `/child-log` (transcript to a temp file). Tool `signal` wired to `child.abort()` — cooperative cancel, nothing is killed. | +494 | Practical doc's *result passing*, plus observability of a child |
| `5884225d4` | 2026-12-14 | The child **stops requesting the builtin `context` tool**: built-in extensions come from `extensionFactories`, which only the CLI supplies, so a child sees what it *discovers* (installed packages, project extensions) — not the parent's loadout. | +51 | Paper §21 (scoped child tool sets) — the question the audit had called moot |
| `bb6540ac5` | 2026-12-14 | README states **why delegation exists**: work in the parent is re-sent every turn and inflates the window, diluting the original goal; a child's transcript is thrown away. | +5 | Practical doc's *context as a working set* |
| `0163ce3ff` | 2026-12-14 | Footer status `delegate: <task> (L1)` while the child runs — the depth visible **before** the guard ever fires. | +59 | §14 (visibility of the recursion bound) |
| `b456bf049` | 2026-12-14 | Nested delegation drawn from the **parent's event stream**: the middle session is headless and has no UI of its own, so the parent watches its `delegate` call and labels it one level deeper. | +70 | §11–§13 (hierarchy) without the map/reduce machinery |
| `f83881fc9` | 2026-12-14 | README says explicitly that the parent draws every level. | +5 | — |
| `53ae88301` | 2026-12-14 | Panel bounds: at most 10 widget lines (`WIDGET_LINE_LIMIT`, mirroring the private `InteractiveMode.MAX_WIDGET_LINES`), newest at the bottom, `... N earlier` for what scrolled off. | +112 | Cost discipline: a chatty child must not grow the parent's screen |
| `38625292a` | 2026-12-14 | README records the 200-entry activity bound (`MAX_ENTRIES`) — older entries are dropped, so a long child cannot grow memory without limit. | +3 | Same |
| `2a414a491` | 2026-12-15 | **Delegation tally**: a second footer status `delegations n · ↑… ↓…` summing every delegation at every depth (each child inherits the parent's tally, so a grandchild's tokens land in the same total), counting streamed assistant messages, tool-result usage, compactions, branch summaries and `appendUsage()` records — but never the parent's own tokens. Carries its own abbreviation and usage reader so it runs on a stock pi; adds cached prompt tokens once a provider reports them. | +544 | Paper's "usage has a slot" (`AgentToolResult.usage`) made visible |
| `32883d196` | 2026-12-15 | Nesting tests from both sides: depth 3 runs, depth 4 refuses and creates no session; `/child` continuation keeps a child's depth; a grandchild's spend reaches the parent tally. | +101 | §14 tests |
| `de3dbb535` | 2026-12-15 | **Grandchild activity relayed up**: each level reports what it sees to the level above through a registry keyed by session manager; the parent draws it one indent deeper (`↳`). | +377 | Observability through two levels with no shared context |
| `70b147f6d` | 2026-12-15 | `/child-detail` develops the newest entry over up to 14 lines (`DETAIL_LINES`), as a component rather than a string array — which is what lets it outgrow the 10 lines the TUI keeps for a widget; `/child-log` appends that entry's whole text under "Newest". | +323 | Progressive disclosure applied to a child's work |
| `f8c4d1a43` | 2026-12-16 | The example is theme aware (reads the active pi theme instead of hard-coded colours). | +47 | — |

## Timeline — keeping the fork's context code out of upstream files

| Commit | Date | What it did | Size |
|---|---|---|---|
| `6a39b2ad7` | 2026-12-12 | `pi-test.sh` gains `--directory` to run pi in another cwd. | small |
| `ffbb61ea9` | 2026-12-12 | The session-manager load test asserts `CURRENT_SESSION_VERSION` (v4) directly. | small |
| `f5408446f` | 2026-12-14 | Fork-only context documentation lives in **`docs/psi-context.md`**: the `context` tool and its actions, `contextPruning.*` settings, `pi.appendContextEdit()`, session format v4. Upstream's `cli.md` / `settings.md` / `extensions.md` / `session-format.md` stay untouched, so pulls never conflict on documentation. | docs |
| `8a761015c` | 2026-12-14 | Fork-only session and compaction logic moved to its own files. | refactor |
| `9af9b3f0a` | 2026-12-14 | The `appendContextEdit` wiring moved out of `agent-session.ts`. | refactor |
| `8c70ee077`, `308845e36` | 2026-12-14 | Fork changelog entries kept in `PSI-CHANGELOG.md`; `AGENTS.md` points at it. | docs |
| `1de2a8973` | 2026-12-15 | `psi-context.md` linked from the documentation navigation. | docs |

## What this changes in the paper-vs-pi audit

- **`call` was built, one level up.** Not as `context.call(targets, prompt)` in the runtime but as a tool the model calls, whose child context is **constructed** (system prompt + pushed instruction) and whose transcript is discarded. The audit's objection — search covers dropped-material retrieval, so `call` has no unique case — stands for *retrieval*; what `delegate` actually buys is **isolation of work**, not retrieval: the parent keeps the answer and loses the trajectory.
- **`call(targets, prompt)` is not what shipped.** The child gets no parent targets: no parent ids, no parent transcript. §7's "constructed context" is enforced by construction, so the whole question of *which* targets a call may address (the audit's Q1) never arises in this design. `push` is still unbuilt.
- **The depth limit returned, differently than the paper proposed.** `MAX_DEPTH = 3`, but the number never reaches the model: depth is recorded per session manager in a `WeakMap` before the child session is created, so a child cannot lie about its level and no tool parameter is wasted. The audit's "skip scoped child tool sets in v1" also no longer applies — a child's tool set is whatever the running pi discovers (`5884225d4`), which is a *scoping answer by accident*: the parent's built-ins, `context` included, are absent in the child.
- **The sub-call cost model the audit described holds.** The child runs its own session with its own provider requests and its own compaction; the parent's prefix cache is untouched, the child pays its own prefills, and the only thing written back into the parent is the result text — uncapped, which is the design's one honest leak (`expectation` steers what comes back, not how much of it).
- **Result passing, not history passing**, in its purest form in this repo: the child's tool calls, thinking and intermediate steps never enter the parent's context, and the footer tally is the only accounting the parent keeps.

## Deliberate limits (from the extension's own README)

- **One child at a time**, blocking; no parallel mode. **Same cwd as the parent** — another project would load its context files and extensions with the parent's privileges.
- **Compaction at every level** (core behaviour), **built-in extensions nowhere** in the child.
- **In-memory child**: nothing written to disk, but the run can still be inspected or stopped after it finished — the child lives as long as the parent session.
- **`delegate` is display-and-transcript discipline, not a memory system**: the widget, the footer label and the tally are display state, cleared with the run and lost on restart.
- Versus the `subagent` example (separate `pi` process, JSONL parsing, real OS isolation, hard kill, no depth guard): `delegate` trades isolation for **visibility inside the parent**, tighter control of the child's session, and a recursion bound.

## State

Branch `me/context-call-return-tool` at `f8c4d1a43` (2026-12-16), `delegate` covered by `test/delegate-extension.test.ts` (nesting depth from both sides, `/child` continuation, tally aggregation across levels). Run it with `pi -e examples/extensions/delegate/index.ts`; to reach the depth guard, install the example (`cp -r examples/extensions/delegate .pi/extensions/`) so the child has the tool too — a `-e` path is not extension-discovered.

**Where the code now lives.** The extension has since been extracted from the fork into its own repository, [`boucaron/pi-extension-delegate`](https://github.com/boucaron/pi-extension-delegate) (0BSD, versioned by tags — `v0.1.11` at the time of writing): `index.ts`, `README.md` and `LICENSE`, nothing else. It declares its two dependencies as `peerDependencies` and carries none of its own, imports only what `@earendil-works/pi-coding-agent` exports publicly (the floor being `pi.appendUsage()`, new in pi 1.10.0), and therefore runs on a **stock pi with no fork and no patched build** — installed with `pi install git:github.com/boucaron/pi-extension-delegate@v0.1.11`. So the split is: the fork carries the session projection, the built-in `context` tool and this commit record; the package carries the delegation tool in the form anyone can install. The package states the design constraint this repo's hardware cares about outright — one child at a time, blocking, **no parallel execution by design**, so a single-slot inference server such as `llama.cpp` never sees two requests at once.

**Not measured yet.** Unlike the projection half ([context-tool-testing-notes.md](context-tool-testing-notes.md)), the delegation side has no numbers in this repo: no tokens-in/answer-out ratio for a real delegation, no cache share for a child's prompt, no comparison of parent window growth with and without delegating. The footer tally is the instrument that makes those measurements possible; the measurements are the next step.
