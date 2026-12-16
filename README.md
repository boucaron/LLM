# llm-system-lab — Local LLM Experiments

Two threads in one repo, measured on real hardware:

- **Local LLM benchmarks** — benchmarking GGUF models with `llama.cpp` on an RTX 5060 Ti 16 GB and a MacBook Air M4 24 GB, with reusable scripts and server configs, plus one-shot HTML generation experiments.
- **Context engineering for agents** — a practical study, a primitives paper, and its shipped implementation in a [pi fork](https://github.com/boucaron/pi/tree/me/context-call-return-tool): a context tool that lets the model evict, search and restore its own working context, plus a call/return extension that runs a task in a child session and returns only its answer, measured end-to-end on the same local hardware.

Also here: two small companion apps (ScopedChat / ScopedChat2) that make the context-projection idea concrete, the **Beyond the Context Window** talk slides, **two installable Pi add-ons** — the `delegate` package and a Zenburn theme — a small library of quick prompts for agent sessions, and a design spec for a harness-side agent progress-reporting tool.

The focus is on **practical usability** of local models (inference speed, memory/VRAM usage, thermal behavior, what agents can actually do on this hardware) rather than model quality comparisons.

**TL;DR:** Benchmarked 20+ GGUF models (7B–35B, dense and MoE) with `llama.cpp` on an RTX 5060 Ti 16 GB and a MacBook Air M4 24 GB: 25–35B MoE models run at **80–105 t/s fully in VRAM** at aggressive quantization, **~137 t/s with MTP**, and **100K–256K context** is possible via Q4 KV-cache + MoE CPU offloading. A 16 GB GPU is a genuinely practical local-LLM machine. On the agent side: a 348-line `context` tool let the model **prune the 533k-token session that built it down to 15%** — eviction, search over dropped material, and restore, reversible, no side storage, on an M4 with a 120k local context — with the llama.cpp cache cost measured from the server log; and the same fork now carries the call/return half, where a delegated task runs in an in-process child session and **only its answer re-enters the parent's context**.

Update 5/12/2026: the daily driver under test is Qwen4-35B-A3B-Unsloth-IQ3-XXS. Still early stage: waiting for new quants and optimized versions for coding. Throughput is similar to the previous daily drivers, capability is higher, memory usage is higher, and the 24 GB barely fits it. With the 20B N-Gram on disk, it behaves more like a 55B model than a 35B model.

Update 8/12/2026: for everyday use I run Qwen4-35B-A3B-ISTA-IQ3_XXS instead: smaller, and as capable as the Unsloth variant.

## Repository layout

```
.
├── macbook-air-m4-local-llm-benchmark.md
├── rtx5060ti-local-llm-benchmark.md
├── rtx5060ti-experimental-results.md
├── rtx5060ti-qwen3.8-27b-experiments.md
├── rtx5060ti-qwen3.8-27b-dflash2-speculative-decoding.md
├── context-engineering-practical-experiments.md
├── context-engineering-primitives.md
├── context-primitives-vs-pi.md      # paper vs pi's implementation, section by section
├── context-tool-timeline.md        # commit-by-commit record of the implementation
├── context-call-return-timeline.md # how `call` landed: the delegate child-session extension
├── context-tool-testing-notes.md   # live pruning session + measured llama.cpp cache cost
├── pi-quick-prompts.md
├── agent-progress.md
├── presentations/
│   ├── beyond_the_context_window_V1.md
│   ├── beyond_the_context_window_V1.pdf
│   ├── beyond-the-context-window-V0.md
│   ├── beyond-the-context-window-V0.pdf
│   └── README.md
├── llamacpp/
│   ├── model.ini        # llama-server profiles (hard-coded paths — see relocate.sh)
│   ├── relocate.sh      # rewrites the model paths for another machine
│   └── README.md
├── scripts/
│   ├── bench.sh         # shared benchmark runner
│   ├── configs/         # per-model settings (one .sh per model)
│   ├── *.sh             # thin per-model wrappers
│   └── context_gen.py   # regenerates the long context-*.txt prompts
├── games/
│   ├── *.html           # Qwen 3.8 27B one-shot games
│   ├── Qwen3.8-Flash-Next/  # Qwen 3.8 Flash Next one-shot games
│   └── README.md
└── others/
```

## Benchmark reports

### [MacBook Air M4 — 24 GB](macbook-air-m4-local-llm-benchmark.md)
Practical local LLM performance on a fanless MacBook Air M4 (24 GB unified memory).
Tests of recent GGUF models (Gemma 4 26B A4B, Qwen 3.x, LFM, Prism Bonsai, Ornith, GLM…) under sustained operation, with attention to thermal throttling, memory usage, and quantized KV cache.

> Note: my daily driver on the Mac is [Tiel-Coder-35B-A3B-UD-IQ3-XXS](macbook-air-m4-local-llm-benchmark.md#tiel-coder-35b-a3b-gguf), a coding-tuned model running at ~26 t/s with a 120K context. It is a re-quantization of Ornith 1.5 35B A3B (Unsloth dynamic imatrix) with improvements for coding work and multi-turn conversations. It really pushes the memory envelope of the 24 GB MacBook Air — you need to be very lean on the remaining memory to run it.
> Update 5/12/2026: the daily driver under test is *Qwen4-35B-A3B-Unsloth-IQ3-XXS*, still early stage, waiting for new quants and optimized versions for coding. Similar throughput, more capable, more memory usage, the 24GB barely fits. It is more a 55B model with the 20B N-Gram on the disk than a 35B model.
> Update 8/12/2026: for everyday use I run *Qwen4-35B-A3B-ISTA-IQ3_XXS* instead: smaller, and as capable as the Unsloth variant.

### [RTX 5060 Ti — 16 GB](rtx5060ti-local-llm-benchmark.md)
Practical local LLM performance on a dedicated 16 GB GPU.
The main report covers the methodology, key findings, trade-offs, and practical recommendations.
Highlights: ~80–105 t/s for 25–35B MoE models fully in VRAM, ~130+ t/s with MTP, and very large context (100K–256K) with CPU offloading of MoE layers.

Companion files with the detailed per-configuration measurements:

- [rtx5060ti-experimental-results.md](rtx5060ti-experimental-results.md) — Qwen 3.6 generation (27B, 35B A3B), Gemma 4 26B, Qwen 3 Coder 30B, other models, CPU offloading, reproducibility
- [rtx5060ti-qwen3.8-27b-experiments.md](rtx5060ti-qwen3.8-27b-experiments.md) — Qwen 3.8 27B across D2/D3 quantizations and ISTA DASLab variants

> Last updated **12/09/2026** — DFlash2 speculative-decoding integration and table updates for Qwen 3.8 27B (`IQ3_XXS GSQ RCO` with MTP and DFlash2). Earlier additions in the same report: Qwen 3.8 27B with Unsloth Dynamic Quant v3.0 (`UD-IQ3_S`), and Ornith 1.5 35B A3B (added 22/08/2026).


### [RTX 5060 Ti — Qwen 3.8 27B with DFlash2 speculative decoding](rtx5060ti-qwen3.8-27b-dflash2-speculative-decoding.md)
Focused study of Qwen 3.8 27B (GSQ RCO `IQ3_XXS`) with a DFlash2 draft model (DFlash2 speculative decoding) on the 16 GB RTX 5060 Ti, across context sizes 32K–162K on real coding tasks (game development in several languages).
Highlights: ~60–65 t/s at 32K–64K, a ~60 t/s burst at 128K dropping to ~40 t/s as the context fills, and a drop to ~23 t/s at 162K where the combined dedicated + shared GPU memory footprint (~16.7 GB) exceeds the card's 16 GB VRAM and offloading becomes the dominant bottleneck.


### RTX 5060 Ti — Qwen 3.8 Flash Next with Strata

> **Last updated: 02/10/2026** — Running Qwen 3.8 Flash Next with the ISTA-DASLAB GQS RCO `IQ3_XXS` quantization on my RTX 5060 Ti, this has become my new daily driver. Thanks to Strata by Niko1221 ([GitHub repository](https://github.com/Niko1221/Strata)), I’m achieving around **60 tokens/s at 128K context**, with peaks of up to **85 tokens/s** on my 64 GB PC. I also managed to reach **200K context using 4-bit quantization**, with similar performance. The Strata configuration itself lives outside this repository (it is not a `llama-server` profile); see `games/Qwen3.8-Flash-Next/README.md` for the one-shot games it generated.

### RTX 5070 Ti — Qwen 3.8 Flash Next with Strata

> **Last updated: 11/11/2026** — I upgraded the GPU in my daily driver to an RTX 5070 Ti, keeping the same system memory capacity. With roughly twice the compute performance and memory bandwidth, I’m still running Qwen 3.8 Flash Next with `IQ3_XXS GSQ RCO` quantization, powered by Strata, an excellent inference engine. The context size is now at 256K — **around 100 tokens/s at 256K context, with peaks up to 150 tokens/s**. Strata continues to deliver excellent inference performance, making this upgrade a worthwhile improvement for my daily local LLM setup.

## Context engineering

### [Context Engineering: Practical Experiments](context-engineering-practical-experiments.md)
A practical study of context engineering for LLMs and agent workflows: why context is a scarce resource, and the techniques for keeping it small and relevant rather than relying on compaction alone.

Key ideas covered:

- **Context as a working set** — a context should contain only what is needed *now*, not everything that might be needed later
- **Selection / filtering** — relevance filtering, deduplication, removing stale or superseded information *before* it enters the context
- **Progressive disclosure** — expose information only when the agent reaches the point where it needs it; prefer pointers to information over the information itself
- **Compression vs. representation** — summarization, extraction, structuring, compilation, and canonicalization as distinct transformations; the best representation depends on the operation that will consume it
- **Forking and context boundaries** — fork conversations to keep explorations and subtasks out of the parent context; boundaries act as both efficiency and correctness boundaries
- **Task specification, isolated execution and merge** — compile a compact task spec, run each work item in a fresh context, and merge only outcomes back into the parent (scale: parent context stays constant regardless of the number of work items)
- **Result passing instead of history passing** — hand over validated outputs and state, not full conversations
- **Information lifecycle** — treat context items as stateful (created → active → superseded → archived), with supersession replacing stale assumptions
- **Agent-system techniques** — externalized state, hierarchical context (progressive refinement), validation before promoting observations to the parent context, and **task checkpointing / state handoff** as a practical alternative to context compaction for long-running agents

### [Context Engineering Primitives (early draft)](context-engineering-primitives.md)
An early draft in which I explore how the LLM and the harness can be given a small set of
context primitives — `context.push()`, `context.mark()` / `context.deleteMarked()`,
and `context.call()` — such that the working context becomes an explicit, mutable
**projection** of an immutable session history, rather than a raw contiguous slice of the
conversation. This enables the agent to keep the context as small as it needs to be and
more relevant to the current computation — removing temporary work (e.g. debugging
trajectories) from the active context while retaining it in history — without ever
destructively modifying the session.

The draft covers the core model (immutable history + materialized projection, analogous to
an append-only event log with a materialized view), the minimal primitive set
(`push` / `mark`–`deleteMarked` / `call`), treating `call()` as a function whose argument
is context, recursion limits (depth and call budgets), and exposing the primitives to the
LLM as ordinary tool calls — with a note on how the projection must respect
message/tool-call/tool-result structure to stay provider-compatible.

### [Context tool: from paper to implementation](context-primitives-vs-pi.md)

The primitives draft meets a real harness. Four linked documents trace the whole arc, ending in shipped, measured code on the pi agent — projection stage pinned at tag [`context-projection-tool-2026-12`](https://github.com/boucaron/pi/tree/context-projection-tool-2026-12) on the [`me/context-projection-tool` branch](https://github.com/boucaron/pi/tree/me/context-projection-tool), continued on [`me/context-call-return-tool`](https://github.com/boucaron/pi/tree/me/context-call-return-tool) (below), both on my [pi fork](https://github.com/boucaron/pi):

- **[The context primitives paper, against pi's implementation](context-primitives-vs-pi.md)** — section-by-section comparison of the draft's primitives against what pi actually built: what is covered, where pi is better (reversible eviction by id, provider-validity rules, cost accounting per edit), what is dropped (`mark`/`deleteMarked`, map/reduce), and what the paper never considered (a size signal for the model, and search over dropped material).
- **[The context tool timeline](context-tool-timeline.md)** — commit-by-commit record of the implementation: `list`/`omit`/`replace`, then the total token line, prune nudge and `search`, then `size`, `restore`, and bounded listing, then the post-tag work (target caps, `list` paging with read-only markers, the search-scope fix). Maps each commit back to the comparison's build list.
- **[Testing notes](context-tool-testing-notes.md)** — the measurements. A live session pruned with the tool itself (85k → 18k tokens, repeated at 76k → 12k under the current caps), and a llama.cpp backend on an Apple M4 where the server log makes the cost concrete: mid-context eviction breaks the prompt cache prefix and forces a re-prefill at ~230 tokens/s — paid once, against freed tokens on every later request. The same session fed 533k input tokens through a 120k window: the model pruned the session that built the tool, on the smallest platform in this repo.
- **[The call/return timeline](context-call-return-timeline.md)** — the deferred `call()` primitive landing as the `delegate` example extension: 17 commits building an in-process child session with a constructed context and an answer-only return, its depth guard, its parent-side visibility (widget, footer label, delegation tally), and what that changes in the comparison's verdicts.

### Pi with Context Management — the shipped implementation

The whole arc above runs in my pi fork on the branch
[`me/context-call-return-tool`](https://github.com/boucaron/pi/tree/me/context-call-return-tool)
(superset of [`me/context-projection-tool`](https://github.com/boucaron/pi/tree/me/context-projection-tool),
tag [`context-projection-tool-2026-12`](https://github.com/boucaron/pi/tree/context-projection-tool-2026-12)):
the projection layer, the built-in `context` tool, and the `call` / `return` half of the draft.
Fork-only documentation: [`packages/coding-agent/docs/psi-context.md`](https://github.com/boucaron/pi/blob/me/context-call-return-tool/packages/coding-agent/docs/psi-context.md).

**Session projection — append-only, session format v4**

- **`pi.appendContextEdit(targetId, edit)`** — `omit` / `replace` / `restore` one earlier entry on the active
  branch; raw history, usage, exports and the UI timeline keep the original entry, and `buildSessionProjection()`
  is what every provider request sends
- **Provider-validity rules** — omitting an assistant message omits its tool results, restoring brings the whole
  attempt back; edits are branch-relative, the latest edit per target wins
- **No side storage** — an omission costs context but stores nothing new

**The built-in `context` tool — six actions, one flat schema** (off by default: `--tools` or `"defaultTools": ["+context"]`)

- **`size`** — the one line giving the tokens the context costs against the model's window
- **`list`** — required `size` (capped at 32), `offset` paging, `kind` filter, entry ids, read-only markers on the
  kinds no edit may change, omitted items hidden unless `includeOmitted`
- **`omit`** (≤ 128 targets) / **`replace`** (shorter content, entry kept) / **`restore`** (≤ 32 targets)
- **`search`** — literal, case-insensitive over the editable items of the active branch *including omitted ones*,
  10 matches with a short window around each
- **Prune nudge** — rides on the `size` line at 75% of the compaction threshold
  (`contextPruning.enabled` / `.fraction` / `.tokens`)

**Call and return — the deferred `call()` primitive, as the `delegate` example extension**

- **In-process child session** (`SessionManager.inMemory` + `createAgentSession()`) — no fork, no child OS process
- **Engineered context per child** — system prompt + the pushed instruction only, never the parent's transcript;
  only the child's final answer returns, its tool calls and intermediate steps do not
- **Return contract stated by the caller** — `task` plus an optional `expectation` (shape, length, fields)
- **Depth guard passed at the call** — `MAX_DEPTH = 3`, no model-facing parameter; every level is a uniform child
  with compaction, the parent's provider registrations copied in (so a `llama.cpp` model works in the child)
- **Visibility without context cost** — a live TUI widget of the child's activity (thinking, tool calls, output
  tail, reply; 10 lines, `... N earlier`), nested levels relayed up one indent, a `delegate: <task> (L1)` footer
  label and a `delegations n · ↑… ↓…` spend tally — all display state, nothing enters the parent transcript
- **Interaction after the fact** — `/child` (steer a child that is still running, or continue a finished one), `/child-cancel`,
  `/child-detail`, `/child-log`; cooperative cancel through the tool's `signal` → `child.abort()`

The extension half has since been extracted from the fork into [`pi-extension-delegate`](https://github.com/boucaron/pi-extension-delegate),
a 0BSD package that runs on **stock pi 1.10.0 or newer** with no fork at all — see [Pi extensions and themes](#pi-extension-delegate).

The projection half is measured end to end in [testing notes](context-tool-testing-notes.md); the two halves are
recorded commit by commit in [context-tool-timeline.md](context-tool-timeline.md) and
[context-call-return-timeline.md](context-call-return-timeline.md) — the call/return side has **no measurements
in this repo yet**, only its instrument (the footer tally).

### ScopedChat — a small POC: the context as a curatable artifact

A tiny Vue 3 + Vite proof-of-concept ([repository](https://github.com/boucaron/ScopedChat)) making the ideas above concrete: a chat app where the
items of a session can be **removed from — and restored to — the model's context without ever being
deleted from the session**, i.e. the working context as an explicit, mutable **projection** of an
immutable history (the same shape as the [context primitives](context-engineering-primitives.md) draft
below, with the user as the curator).

Three operations on that projection:

- **Remove / restore** — drop a turn from the model's context while keeping it stored, and bring it back any time (`hideItems` / *Restore*) — the `mark` / `deleteMarked` pair of the primitives draft, applied by hand
- **Inline edit** — modify a turn; the turns that follow it are superseded and hidden from the context, but remain restorable
- **Fork, and selective fork** — the classic fork (whole session, source untouched) plus a variant where you choose exactly which items the new context carries

It stays honest about what the model actually sees: the single `buildMessages()` that renders the
visible *Working memory* panel is the same list POSTed to the model, so the context is always visible
and editable instead of implicit. Priorities in that order: **quality** first (don't contaminate the
model with stale, contradictory or wrong turns), then **size**, then **performance**.

Local inference throughout — it POSTs to a `llama.cpp` OpenAI-compatible server
(`/v1/chat/completions`, SSE streaming), with an *OpenAI mode* toggle for plain OpenAI-compatible
backends (vLLM, LM Studio, LiteLLM). TypeScript, Vitest suite, no UI framework, 0BSD like this repo.

### ScopedChat2 — the polished continuation: Quasar UI, Vditor Markdown

A more polished version of ScopedChat ([repository](https://github.com/boucaron/ScopedChat2)) — currently **experimental** in status (stable, well-tested domain layer; the UI and integrations may still move).

The original ScopedChat is its stable **domain layer**: same session model,
`buildMessages`, fork/modify/remove-restore logic, and the Vitest suite. ScopedChat2 keeps that untouched
and makes the projection tangible with:

- **Quasar** (used as a library, native elements skinned with `q-*` classes) for a friendlier UI, including dark mode
- **[Vditor](https://github.com/Vanessa219/vditor)** as a real Markdown editor for the composer, inline edits, and read-only message rendering
- **Streaming thinking tokens** with a show/hide toggle, and a selectable thinking level (`off / low / medium / high`, mapped to `reasoning_effort` or llama.cpp's `thinking_budget`)
- **9 languages** (en, de, es, fr, ja, ko, pt-BR, ru, zh-CN), local-first sessions in `localStorage` with JSON import/export

Same local-inference stance as the original: any OpenAI-compatible endpoint, loopback or LAN, with loopback
endpoints routed through Vite's dev proxy so no CORS is needed. TypeScript, Vitest suite, 0BSD.

## Presentations

### [Beyond the Context Window](presentations/beyond_the_context_window_V1.md)
Slide-decomposed Markdown (Slidev) for the talk *Beyond the Context Window — Decoupling session size from context size: Model Dynamic Context Control* (Julien Boucaron, 16 December 2026).
The spoken counterpart of the [context engineering](context-engineering-practical-experiments.md) thread: a coding session accumulates more knowledge than any context window can hold, so the agent itself — not just the harness — should decide what stays in its active working context.

> **Last updated 16/12/2026** — 37 slides, brought in step with the shipped implementation: the `context` tool as it now stands (`size` · `list` · `omit` · `replace` · `restore` · `search`, append-only edits, the prune nudge), a new *Delegation as implemented in Pi* slide for the `delegate` call/return extension, the measured prompt-cache cost, and the delegation measurements still missing.

- [`beyond_the_context_window_V1.md`](presentations/beyond_the_context_window_V1.md) — the current version
- [`beyond_the_context_window_V1.pdf`](presentations/beyond_the_context_window_V1.pdf) — PDF export of the current version
- [`beyond-the-context-window-V0.md`](presentations/beyond-the-context-window-V0.md) — the earlier draft
- [`beyond-the-context-window-V0.pdf`](presentations/beyond-the-context-window-V0.pdf) — PDF export of the earlier draft

Both PDFs are Slidev exports of the Markdown sources; regenerate them from the `.md` files when the slides change. See [presentations/README.md](presentations/README.md) for the file list, the deck status and the export command that works on this machine (`@slidev/cli`, not `npx slidev`).

## Agent practice

### [Pi — Quick Prompts Library](pi-quick-prompts.md)
The short, copy-paste prompts I actually use day to day with my coding agent (**Pi**), grouped by intent.
They are the operational counterpart of the [context engineering notes](context-engineering-practical-experiments.md):
not a new mechanism, just a few small, reusable instructions that keep a session cheap to continue, to audit and to talk to.

Three families of prompts:

- **Context preservation & handoff** — the `you are out of context` prompt and its variants: write what is done and what
  remains in the appropriate file, do nothing else (no babble, no side job), then emit the short prompt that resumes the job
  in the next session. Variants: **standard**, **git protection** (do not commit the handoff/progress file),
  **minimal handoff** (compress the output to the minimal set of information, so the next session has less to read)
- **Progress tracking & recovery** — `Stop !` and get a short, synthetic table of what is done and what remains; and the
  recovery variant used when a session did not finish correctly (check what happened, what is done, what remains, then table)
- **Communication & interaction** — `Plain english, self context, self content and recommendation`, plus the variant where
  the agent asks **one question at a time** and waits for the answer

> These prompts are not features, they are habits: the handoff ones only work because the agent is expected to persist state
> in files first (see **task checkpointing / state handoff** in
> [context-engineering-practical-experiments.md](context-engineering-practical-experiments.md)), and the progress prompts are the
> prompt-level equivalent of the [agent progress reporting](agent-progress.md) tool — one asks for the table ad hoc, the other
> lets the harness maintain it.

## Agent harness design

### [Agent Progress Reporting](agent-progress.md)
A generic, model-accessible tool that lets the LLM create and maintain its own progression structures
(steps, milestones, groups or arbitrary items) and publish updates to them, while the harness owns the
presentation: a compact indicator in the existing status line (`Current Task: Implementing parser ·
Step 5/10`) plus an expandable detail view.

Key points of the spec:

- **Model-defined structure** — no predefined workflow, hierarchy or status vocabulary; the model decides what to report and how to organize it, and can reshape the structure during execution
- **Concurrent structures** — multiple progressions can coexist in a single session (different tasks, parallel workflows, multi-agent systems)
- **Small tool surface** — `create_progress` / `update_progress` / `add_progress_item` / `update_progress_item` / `remove_progress_item` / `delete_progress`, over a minimal `Progress { id, title, description?, items[] }` model
- **Real time and lightweight** — updates are reflected immediately, tool calls stay simple and inexpensive, and the interface stays non-intrusive
- **Presentation-independent** — the harness owns rendering; the same data can feed several presentation layers
- **Architecture-independent** — no assumption about the model, the agent design or the task type

> Status: **design spec / draft** — not implemented in this repo. It pairs naturally with the
> [context primitives](context-engineering-primitives.md) draft: a progress structure is another form of
> **externalized state** — durable, cheap-to-update state kept outside the message history instead of
> being re-derived from it.

## Pi extensions and themes

Small shipped add-ons to the agent, outside the fork.

### [pi-extension-delegate](https://github.com/boucaron/pi-extension-delegate)

The `call` / `return` half of the [context primitives](context-engineering-primitives.md) draft, extracted
from the fork into its own package (0BSD, versioned tags):
`pi install git:github.com/boucaron/pi-extension-delegate@v0.1.11`, or `pi -e ./pi-extension-delegate` for a single run.

- **No fork required** — stock pi 1.10.0 or newer: it imports only what `@earendil-works/pi-coding-agent`
  exports publicly (the floor is `pi.appendUsage()`, new in 1.10.0), declares its two dependencies as
  `peerDependencies` and carries none of its own, and brings its own token formatter and usage reader
  instead of reaching for helpers the footer keeps private
- **The same shape as the fork's example** — in-process child session, constructed context, answer-only
  return, `MAX_DEPTH = 3`, the activity panel and the delegation tally
  ([design record](context-call-return-timeline.md))
- **Made for a single-slot machine** — one child at a time, blocking, deliberately: no parallel agent
  execution, so a `llama.cpp` server that handles one request at a time never sees two

### [pi-zenburn-theme](https://github.com/boucaron/pi-zenburn-theme)

A [Zenburn](https://github.com/jnurmine/Zenburn) dark theme for pi (MIT) — `zenburn.json`, validated against
pi's theme schema, painted with Zenburn's own colours, with `green` deliberately mapped to Zenburn's light
gray so success states read as neutral and the thinking-phase tokens stay blue. It ships with
`zenburn-background.ts`, because pi only *reads* the terminal background and never sets it: the extension
paints `#3f3f3f` for the duration of a session and resets it on shutdown. Install by dropping
`zenburn.json` in `~/.pi/agent/themes/` (then `/reload`), or by naming the repository in the `themes`
setting of `~/.pi/agent/pi.json`. Its test guards the failure mode that makes pi reject a theme —
`Variable reference not found`.

The [delegate](#pi-extension-delegate) panel is theme-aware (fork commit `f8c4d1a43`), so delegation
activity follows whichever theme is active.

## Benchmark scripts

### `scripts/`
Self-contained bash benchmark scripts for the **MacBook Air M4** run, one per model. They are not portable to Linux/Windows — memory and swap measurement relies on macOS-specific commands (`sysctl vm.swapusage`, `memory_pressure`, `vm_stat`).

All scripts are thin wrappers around the shared runner **`bench.sh`**: each one execs `bench.sh <name>`, and the per-model settings (model GGUF name, `llama-server` flags, optional binary path) live in **`scripts/configs/<name>.sh`**. Benchmarks can also be run directly with `./bench.sh <config>` (run with no argument to list the available configs).

Each run:

1. Locates its `llama-server` binary and model GGUF (expected in the parent directory, e.g. `../<model>.gguf`)
2. Starts a `llama-server` instance with the model-specific flags from its config
3. Runs a set of prompts and measures generation throughput, memory usage, and swap/pressure
4. Writes results to `scripts/results/` (gitignored):
   - `llama_benchmark_<timestamp>.csv` — benchmark numbers
   - `llama_output_<timestamp>.txt` — full transcript

| Script | Model |
| --- | --- |
| `Ornith-1-9B-Q4_K_M.sh` | Ornith 1.0 9B (Q4_K_M) |
| `Ornith-1-9B-Q4_K_M_MTP.sh` | Ornith 1.0 9B with MTP speculative decoding |
| `gemma-4-26B-A4B-it-UD-IQ2_XXS_reasoning_off_kvcache_tinybench.sh` | Gemma 4 26B A4B (IQ2_XXS, reasoning off, quantized KV cache) |
| `prism-bonsai-27B-Q1_0.sh` / `prism-bonsai-27B-Q2_0.sh` | Prism Bonsai 27B (Q1_0 / Q2_0) |
| `qwen3-coder-30B-A3B-Instruct-UD-IQ2_XXS.sh` | Qwen3 Coder 30B A3B (IQ2_XXS) |
| `qwen3.6-35B-A3B-UD-IQ2_XXS_Instruct.sh` | Qwen3.6 35B A3B (IQ2_XXS) |

### `scripts/context_gen.py`
Generates a deliberately long, repetitive text prompt used to fill large context windows (up to 256K tokens) reproducibly, so that benchmarks test sustained inference performance rather than content quality.

Running `cd scripts && python context_gen.py` regenerates all four `context-*.txt` files (32K/64K/128K/256K) in the `scripts/` directory; they are gitignored and kept out of the repository since they can be regenerated at any time.

## Llama.cpp configuration

### `llamacpp/model.ini`
`llama-server` configuration profiles (version 1) for Qwen 3.8 27B variants, tuned for the **RTX 5060 Ti 16 GB** run (VRAM-driven context sizes, CPU offloading of MoE layers), all using flash attention, q4_0 KV cache, and medium reasoning effort:

| Profile | Context | Speculative decoding |
| --- | ---: | --- |
| `Qwen3.8-27B-UD-IQ3_S` | 120K | MTP (`draft-mtp`, n-max 2) |
| `JB_...GSQ-RCO-IQ3_XXS` | 240K | none |
| `JBMTP_...GSQ-RCO-IQ3_XXS` | 170K | MTP (`draft-mtp`, n-max 2) |
| `JBMT2P_...GSQ-RCO-IQ3_XXS` | 162K | MTP (`draft-mtp`, n-max 2, q4_0 draft KV cache) |
| `JBDRAFT{Tiny,Small,Normal,Large,Big}_...GSQ-RCO-IQ3_XXS` | 32K / 64K / 96K / 128K / 162K | DFlash2 (`draft-dflash`, DFlash2 draft model, n-max 4) |

The `JBDRAFT*` profiles are the configurations used in the [DFlash2 speculative decoding report](rtx5060ti-qwen3.8-27b-dflash2-speculative-decoding.md) (`JBDRAFTBig` is the verbatim config quoted there).

## One-shot generation experiments

### `games/`
Single-page HTML games generated in one shot with Qwen 3.8 27B — a '90s neon aesthetic throughout:

- `neonpong.html` — Pong
- `neontetris.html` — Tetris
- `neonbreakout.html` — Breakout
- `neonsnake.html` — Snake

And in `games/Qwen3.8-Flash-Next/`, the same one-shot approach run with Qwen 3.8 Flash Next
(ISTA-DASLab GSQ RCO `IQ3_XXS`) via Strata:

- `micromachines.html` — Micromachines
- `neonpinball.html` — Pinball
- `neontetris.html` — Tetris (Flash Next variant)

See [games/README.md](games/README.md) for the exact prompts and server flags used.

### `others/`
Single-page HTML experiments:

- `miniraytracer.html` — a software raytracer (no external API) rendering a reflective sphere, checkerboard ground, and clouds — a nod to early 1990s raytracing
- `pagodascene.html` — a Three.js scene: orbital camera around a pagoda at daytime, green ground, trees

See [others/README.md](others/README.md) for the prompts used.

## License

Released under the [0BSD (Zero-clause BSD) license](LICENSE): use, copy, modify, and/or distribute for any purpose, with no conditions and no warranty.
