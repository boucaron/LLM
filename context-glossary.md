# Context glossary

> **Summary.** Shared definitions of the terms used across the six `context-*` documents (`context-engineering-practical-experiments.md`, `context-engineering-primitives.md`, `context-primitives-vs-pi.md`, `context-tool-testing-notes.md`, `context-tool-timeline.md`, `context-call-return-timeline.md`). One line per term, grouped by theme. The core vocabulary — projection, eviction, nudge, prune, branch — is consistent across all six documents; learning those five terms plus `delegate` carries everything else.

## Core concepts

| Term | Meaning | Used in |
|---|---|---|
| Context (working context) | The working information the LLM actually sees each turn — a projection of the session, not the session itself. | all |
| Working set vs database | Context should hold only what the current computation needs; persistent storage holds the rest. | practical |
| Immutable history | The session log is append-only; nothing is destroyed by eviction. | paper, vs-pi, timeline |
| Projection / materialized view | A computed view of the immutable history; what the model receives per request. | paper, vs-pi, timeline |
| Eviction | Removal of material from the working projection only; reversible, history intact. | all |
| Supersession | An item's lifecycle state (live / superseded / archived); stale information is a bug. | practical |
| Progressive disclosure | Pointers and summaries instead of full content; details fetched on demand. | practical |
| Fork | Branching a context for exploration without polluting the parent. The paper (§7) explicitly rejects fork/merge in favour of an explicitly constructed child context — which is what `delegate` implements. | practical (vs paper), call-return |
| Compaction | Summarizing/compressing history to fit the window; lossy. | practical, vs-pi |
| Handoff | A continuation-preserving checkpoint; the practical doc's alternative to compaction. | practical |
| Context boundary | A scoping boundary that keeps unrelated material out of a computation. | practical |
| Externalized state | Persistent state kept outside the context (the RAM-vs-disk analogy). | practical |

## pi `context` tool surface

| Term | Meaning | Used in |
|---|---|---|
| `context` tool | pi's model-facing tool for managing its own context; six actions: `list`, `size`, `omit`, `replace`, `restore`, `search`. | vs-pi, timeline, testing |
| `list` / `size` | `list` prints at most 32 items (required `size`, capped) with ids, kind, edit state, token count and a 160-char preview; `size` prints only the total line. | vs-pi, timeline, testing |
| `offset` / `kind` | Page through a long list: `kind` narrows to one kind **before** `offset` skips items. | timeline |
| Editable vs read-only | Which entries an edit may target: user, assistant, tool-result, custom. The rest (system, compaction, bash execution, branch summary) are listed and marked read-only. | timeline, testing |
| `omit` / `replace` | Evict items from the working context / swap an item's content for a summary. | vs-pi, timeline, testing |
| `restore` / `search` | Undo a prior omit/replace / retrieve text from editable items on the active branch, including omitted ones (up to 10 matches, a short window around each). | timeline, testing |
| Caps | One call cannot rewrite the context: omit 128 targets, restore 32, list 32 items, search 10 matches, replacement 10,000 characters. | timeline |
| Attempt group | An assistant entry plus all its tool results, treated as one eviction unit so the conversation stays valid. | vs-pi, timeline |
| Tagged-union edit entries | Format v4 encoding that distinguishes edit kinds by a tag instead of `in` checks. | timeline |
| Branch / active branch | The current line of conversation; edits are branch-relative. | vs-pi, timeline |
| Provider-corrected count | Token count reconciled with the provider's actual usage, versus the local estimator. | testing, timeline |
| Estimator drift | The local estimator's `freed` numbers differ from reality; trust the next `size`. | testing |
| Nudge / prune nudge | A reminder line emitted when context crosses a fraction (default 0.75) of the compaction threshold. | vs-pi, timeline, testing |
| Compaction threshold | Window-minus-reserve size at which pi auto-compacts. | vs-pi, timeline |
| Flat schema | One flat JSON schema for tool arguments, compatible with llama.cpp grammars. | vs-pi, timeline, testing |
| Depth limit (`MAX_DEPTH`) | The paper's recursion bound on nested `call`s. Deferred with `call` in the projection stage; shipped with it on `me/context-call-return-tool` as `MAX_DEPTH = 3`, recorded per session manager at the call, never a model-facing parameter. | paper, vs-pi, call-return |

## Call / return — the `delegate` extension

| Term | Meaning | Used in |
|---|---|---|
| `delegate` | The example extension that builds the paper's `call()`: hand a task to a child session and get its final answer back. | vs-pi, call-return |
| Child session (in-process) | `SessionManager.inMemory(cwd)` + `createAgentSession()` inside the parent's own process — headless, no fork, no child OS process, nothing written to disk. | call-return |
| Constructed child context | The child starts from its system prompt plus the pushed instruction only — never the parent's transcript — and its transcript is discarded. | paper, vs-pi, call-return |
| `task` / `expectation` | The call's two parameters: the work, and the shape/length/fields the caller wants back (the return contract travels with the instruction, since the child cannot see the parent). | call-return |
| Result passing (vs history passing) | Hand back validated outcomes, not the trajectory that produced them: the answer returns, the child's thinking and tool calls do not. | practical, call-return |
| Activity relay | Each level reports what it sees to the level above through a registry keyed by session manager, so the parent draws nested levels (`↳`) though the middle sessions have no screen. | call-return |
| Delegation tally | `delegations n · ↑… ↓…` footer status summing every delegation at every depth, display state only, never written to the transcript. | call-return |
| `/child` family | `/child` (steer a running child, continue a finished one), `/child-cancel`, `/child-detail` (develop the newest activity line), `/child-log` (write the child's transcript to a file). | call-return |

## Backend and measurement

| Term | Meaning | Used in |
|---|---|---|
| llama.cpp | The local inference server used for the measurements. | testing |
| Slot prompt cache / prefix cache | llama.cpp's per-slot cache of already-computed prompt prefixes. | testing |
| LCP (longest common prefix) | The shared prefix between consecutive requests; a mid-context edit shortens it and breaks the cache. | testing |
| Re-prefill | Recomputing the whole prompt after a cache break — the real cost of mid-context eviction. | testing |
| `f_keep` / `f_sim_best` | llama.cpp log ratios: fraction of tokens kept from cache / best-match position. | testing |
| t/s, M4 | Tokens per second (throughput); Apple M4 hardware. | testing |
| PoC | Proof of concept. | vs-pi, timeline |
| Session format v4 | The on-disk session file format version the tool writes. | timeline |
