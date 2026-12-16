# The context primitives paper, against pi's implementation

> **Summary.** A section-by-section audit of the primitives paper (§0–31) against pi's shipped `context` tool. Verdict per idea: immutable history and the projection are done and better than the paper specifies; `mark`/`deleteMarked`, map/reduce and checkpointing are dropped; `push` remains deferred, while `call` — with its recursion depth limit — shipped afterwards on the successor branch as the `delegate` extension ([context-call-return-timeline.md](context-call-return-timeline.md)); the total token line, a threshold-keyed prune rule, and session search are worth building. Key findings: search covers dropped-material retrieval for no request, so `call` loses its unique case; and the model has no size signal at all today. Built/not-built status below is superseded by `context-tool-timeline.md` — see the banner.

*Jargon used across the six context documents is defined in [context-glossary.md](context-glossary.md).*

Working document. Testing notes and measured backend costs: [context-tool-testing-notes.md](context-tool-testing-notes.md); build timeline: [context-tool-timeline.md](context-tool-timeline.md). It walks the paper's own plan (`context-engineering-primitives.md`, sections 0–31) and marks, section by section, what pi already does, what it does not, where pi's implementation is *better* than the paper's design, and what is worth building versus dropping.

> **Status note (added 2026-12-10, updated 2026-12-13).** This document records the state as of `066bb67cc` (2026-12-06): three actions (`list`/`omit`/`replace`), 348 lines of `tool.ts` + `items.ts`. The build items it lists as open — the total token line, the prune rule, search, `restore` (Q6) — all shipped on 2026-12-08/09; see [context-tool-timeline.md](context-tool-timeline.md), which supersedes the built/not-built status below. As of `93afdb5bb` (2026-12-13) the tool is six actions over `tool.ts` 469 + `items.ts` 252 + `search.ts` 54 lines, with `list` paging (`offset`/`kind`, capped at 32 items) and every entry listed read-only or editable. The verdicts and reasoning stand; only the status is stale.

> **Call/return update (added 2026-12-16).** The work continued on [`me/context-call-return-tool`](https://github.com/boucaron/pi/tree/me/context-call-return-tool): `call` shipped as the **`delegate` example extension** — an in-process child session with a constructed context, returning only its final answer — with its `MAX_DEPTH = 3` guard and the child tool-set question live. Commit by commit in [context-call-return-timeline.md](context-call-return-timeline.md). Every verdict below that is conditioned on `call` being deferred (`mark`/`deleteMarked` reasoning is unaffected; items 4, 5 and 6 of the dropped list, §D's recommendation, §E's, and Q3–Q5) should be read with that update; the rest stands unchanged.

**Sources**

| Ref | What it is |
|---|---|
| `466db0fec` — *feat: add canonical session context boundaries* (2026-09-21, on `origin/main`) | The projection layer: `buildSessionProjection()`, `projectContextEntry()`, `ContextEditEntry`, `pi.appendContextEdit()`. 3,632 insertions. |
| `066bb67cc` — *feat(coding-agent): built-in context tool for model-side context projection* (2026-12-06, `me/context-projection-tool`) | The `context` tool: `list` / `omit` / `replace`, model-facing. 1,016 insertions. |
| `2255abe30` — *feat(coding-agent): example extension delegating a task to an in-process child session* (2026-12-13, on what is now `me/context-call-return-tool`) | The `call`/`return` half, built later: `delegate` — in-process child session, constructed context, answer-only return, `MAX_DEPTH = 3`. 520 insertions; 17 commits in total to `f8c4d1a43`. |
| `packages/coding-agent/src/extensions/context/{tool,items}.ts` | 199 + 149 lines. |
| `packages/coding-agent/src/core/session-manager.ts` | Projection, edits, entry types. |
| `packages/coding-agent/src/core/compaction/` | Automatic compaction, branch summarization, `completeSummarization()`. |

**Verdict in one table**

| Paper primitive / idea | Pi status | Verdict |
|---|---|---|
| Immutable history | Built (pre-existing) | Done |
| Working context as projection | Built (`466db0fec`) | Done |
| Eviction without deletion | Built, per-entry by id | Done, differently — see §B |
| `mark()` / `deleteMarked()` scope | Not built | **Drop.** Superseded by explicit ids |
| Search over the session branch | Not built; retrieval is free to add | **Build.** The retrieval half — see §H |
| `push(data)` | Not built, but 90% free | **Defer.** Its remaining use is injecting external facts |
| `call(prompt)` | Deferred at the time of this audit; **built 2026-12-13** as the `delegate` extension, one level up | **Deferred, then built.** Not `call(targets, prompt)` — a child session with a constructed context; see §H, `context-call-return-timeline.md` |
| Recursion depth limit | Not built at the time; **built with `call`** as `MAX_DEPTH = 3`, depth passed at the call | **Returned** — see §E |
| Provider-valid projection | Built, better than the paper specifies | Done |
| A signal for *when* to evict | Not built; guidance says what, not when | **Build.** Small — see §G |
| Net cost of a sub-call | Now arises: the `delegate` child runs its own requests, own compaction | **Confirmed as analysed** — parent cache untouched, result text is the only write-back |
| Map/reduce, planning, orchestration | Not built | **Drop.** Prompt-level, not runtime |

---

## A. Foundations — paper §0, §1, §2, §15, §16, §17

**Paper says.** History is an immutable event log. The working context is a materialized projection of it. Eviction touches the projection only. Context operations are themselves events. "History is persistent storage, context is RAM."

**Pi has.** Exactly this, and it shipped in September, three months before the tool:

- Session entries are append-only; the file is the source of truth.
- `buildSessionProjection()` walks the active branch and produces model-visible entries. `projectContextEntry(entry, edit)` applies one entry's latest edit.
- `ContextEditEntry` is an append-only edit: `targetId` plus `replacement` (`null` = omit). Last edit on the branch wins. Edits are **branch-relative**: navigating before an edit reveals the original again.
- The operations are events — `docs/session-format.md` documents `context_edit` as a session entry type alongside `message`, `custom_message`, `branch_summary`, `compaction`.

**Gap.** None on the architecture. The paper's §16 checkpoint idea ("so every operation does not need to be replayed") is unnecessary: pi rebuilds the projection per request, which is cheap relative to the LLM call it precedes.

**Better than the paper.** The paper says "the materialized projection can also be checkpointed periodically." Pi does not checkpoint and does not need to. The paper's checkpoint is speculative complexity.

**Do / don't.** Nothing to build.

---

## B. Eviction — paper §3, §4, §22, §23

**Paper says.** `mark()` opens a scope, work happens, `deleteMarked()` evicts everything since. §23 argues markers exist so the model does not have to name entry ids. §22 says `push` should stay simple and internal ids should stay hidden.

**Pi has.** The opposite choice, deliberately:

- `context list` prints items with their entry id, kind, edit state (`projected` / `omitted` / `replaced`), token count, and a 160-char preview (`items.ts`, `PREVIEW_CHARS`). Since `ae2849a16` it is bounded and paged: at most 32 items per call whatever `size` asks, `offset` pages past the items already listed, `kind` narrows to one kind **before** `offset` pages, omitted items stay hidden unless `includeOmitted` is true, and every entry is listed — including the kinds no edit may change, which are marked read-only (`system`, `compaction`, `bash_execution`, `branch_summary`).
- `context omit` takes explicit `targets: string[]`.
- `context replace` takes one `target` plus `content`.

So ids are the interface. The paper's marker scope is absent.

**Why pi's choice is right.** The paper's ergonomic win depends on the model reliably calling `mark()` *before* the work it wants to discard. Nothing in the paper addresses what makes an LLM do that. A model that forgets leaks the entire session into context — the exact failure the primitive exists to prevent. Explicit ids are checkable, `list` is one round trip, and the model sees the token cost per item before choosing.

**Pi also has three validity rules the paper never wrote** (this is the paper's §29 "biggest implementation subtlety", which the paper waves at and stops):

1. `targetGroupIds()` (called `omitGroupIds()` when this was written) — omitting a tool result or an assistant message expands to the whole attempt group (issuing assistant entry plus its tool results), so no orphaned `tool_use` remains. `restore` uses the same expansion, so restoring a result brings its attempt back.
2. `replaceTarget()` refuses an assistant message whose tool calls still have results — "omit that attempt instead."
3. `currentAttemptIds()` blocks editing the request that is currently running.

Plus caps so one call cannot rewrite the whole context: `MAX_OMIT_TARGETS = 128`, `MAX_RESTORE_TARGETS = 32` (restore puts tokens back, so it stays far below omit), one target for `replace`, `MAX_LIST_ITEMS = 32`, and `MAX_REPLACEMENT_CHARS = 10,000`. The omit cap was 20 when this document was written and was raised in `1d7ed1b17`.

**Better than the paper.** Reversibility. The paper asserts material is "restorable" but its minimal set has no restore primitive; from the model's view `deleteMarked` is one-way. In pi, `context_edit` is append-only and last-edit-wins, so restoring an omitted item is another edit on the same id, and `/tree` navigation before the edit reveals the original. Restorable is a property of the storage, and reachable.

**The goal this serves: never reach the threshold.** Eviction here is not a cleanup step at the end. Context accumulates material that stops being relevant long before it becomes *errors* — explorations across several cases, dead ends, information already absorbed. Removing it progressively keeps the context small continuously, so compaction never fires. That is a different aim from compaction, and it is what the shipped tool is for.

**Do / don't.**

- **Drop `mark`/`deleteMarked`.** Adding it on top of `omit` is mechanically easy (record a mark entry, `deleteSince` = omit every id after it) but it duplicates `omit(targets[])`, and the paper itself calls the stack form "sufficient for an initial implementation" (§4). It is optional convenience with a real failure mode.
- **Keep ids.** §22's "ids should stay hidden" is wrong for a model-facing API; the model needs to choose, and choosing needs an address.

---

## C. Construction — paper §5, §22

**Paper says.** `context.push(data)` adds a chosen item, so context need not be a contiguous slice of the conversation.

**Pi has.** Nothing model-facing. But the storage half exists:

- `SessionManager.appendCustomMessageEntry(customType, content, display, details)` (session-manager.ts:1395).
- `sessionEntryToContextMessages()` projects a `custom_message` to a model-visible message.
- `isContextEditableEntry()` already includes `custom_message`, so a pushed item is listable, omittable and replaceable by the same tool.

**Gap.** One `ExtensionAPI` method next to `appendContextEdit`, and one action on the `context` tool. That is all.

**One real limit.** A pushed entry lands at the **end** of the branch. The paper's §5 picture — assemble a context from chosen pieces in any order — is only reachable as "chosen pieces, then the new item last." That is enough for the sequential `push → call → push` loop the paper itself declares sufficient (§10), so it blocks nothing in v1.

**Do.** Build it. Small, and it is the prerequisite that makes `call`'s result reusable as input.

---

## D. Computation — paper §6, §7, §8, §9, §10, §11, §12, §13

**Paper says.** `context.call(prompt)` runs one LLM computation over a context the caller constructed, and the result is pushed back. §7: this is not fork/merge, because the child receives only what the caller chooses. §9: summarization is just a call, so no separate primitive. §10: sequential composition is enough; no parallelism, no map/reduce, no orchestration. §11–13: map/reduce, hierarchical planning and bottom-up synthesis fall out of the same primitive.

**Why this is not compaction, and not a duplicate of it.** Compaction and progressive eviction differ in three ways:

- **Reactive versus proactive.** Compaction fires at a threshold. Until then the model keeps *reading* dead material on every request, and the cost is not only tokens — it is noise in attention. A model carrying 40 stale build attempts answers worse than one carrying three root causes, while no threshold is crossed.
- **Lossy and whole versus precise and partwise.** Compaction summarizes everything old and replaces it; you do not choose what survives. Eviction deletes specific judged-dead items and leaves everything else byte-identical.
- **One event versus many.** Compaction reshapes the session once. Eviction is many small, reversible edits.

The shipped tool already does the second kind, so this is an argument that `list`/`omit`/`replace` are the load-bearing piece — not that `call` duplicates them.

**Pi has.** No model-facing `call`. But the runtime precedent is already in the repo and is not hypothetical:

- `completeSummarization(model, context, options, streamFn, retry, callbacks)` (compaction.ts:620) is literally `call(Context, Prompt) → Result`. It wraps one LLM call in the retry policy.
- Branch summarization already feeds it entries collected from a branch, with context edits applied first via `projectContextEntry`.
- `serializeConversation()` flattens messages to text for a one-shot call.
- `completeSummarization` forces `cacheRetention: "none"` and a fresh routing id — the internal call does not poison the main request's prefix cache.

**The wiring a tool has today.** `ExtensionContext` (extensions/types.ts:352) exposes `model`, `modelRegistry` (API-key resolution), `signal`, `sessionManager`, `getContextUsage()`. Appends go through `pi`, exactly as `createContextToolDefinition` already receives `options.api`.

**So the shape is:**

```
select target entry ids
  → projectContextEntry / buildSessionProjection
  → build TranscriptContext (serializeConversation or content blocks)
  → completeSummarization(...)
  → return { content: [text], details: {…}, usage }
```

**Where pi is better than the paper — the return.**

The paper imagines the result as a return value floating outside the conversation, then needing `push(result)` to bring it in. In pi, `ToolDefinition.execute()` returns `AgentToolResult<TDetails>` (extensions/types.ts:677), which the agent loop records as a `toolResult` message entry. The result is therefore:

- in context automatically,
- listed by `context list`,
- omittable and replaceable by the same tool.

The paper's `push(result)` step disappears. And usage has a slot: `AgentToolResult.usage` — "Usage from the tool execution itself… Not part of main LLM context accounting" — flows to `message.usage`. Note today `message.usage` is written only by the nested-tool-call recorder (agent-session.ts:1201), which sums *nested tool* usage; a raw `completeSummarization` call is not a nested tool call, so returning `usage` straight from `execute()` is the direct route. `pi.appendUsage({ kind: "context-call", … })` is the alternative if it should also count in session totals.

**Where the paper is better than pi's likely first cut — argument shape.** §7's insistence that the child gets a *constructed* context, not an inherited one, argues for `call(targets, prompt)` rather than `push` then `call`. Pi's id-based `list` makes target selection cheap, so pi can implement the paper's stronger version more easily than the paper's own primitive set does.

**Where `call` has unique value: material the parent can no longer see.**

For a region still in the parent's context, `call` saves little versus "model writes a summary, then omits the region" — the parent can already read it, and `replace` can already store a shorter version. The capability that exists nowhere else is over material the parent has dropped:

```
omit a large region            → parent's context shrinks; region stays in history
call(targets, "summarize")     → fresh cache over the region the parent dropped
return the stub                → parent keeps a compressed version
```

Verified in code: `projectContextEntry` returns `[]` for `replacement: null`, so an omitted entry contributes zero tokens — but it stays in `view.entryById`, so `list` still shows it as `omitted` and it remains a valid target for `omit` or `replace`. The parent cannot summarize a region *after* dropping it, because it has no view of it. That is a capability, not a duplicate.

**This makes one decision load-bearing:** if `call` may only target *visible* items, the unique case above disappears and `call` collapses back into "compress something I can already see." If it may target omitted items, it does something new.

**Resolved: neither.** The retrieval case is better served by searching the session, which costs no request and needs no reading (§H). With search covering dropped material, restricting `call` to visible items leaves it with no case that `replace` plus a written note does not already cover. See §H for the consequence.

*Revisited 2026-12-16:* the resolution held for **retrieval**, and `call` was built anyway on a different axis — the `delegate` extension gives the child **no parent targets at all** (no ids, no transcript), so Q1 never arises in that design. What delegation buys is **isolation of work** — the parent keeps the answer and loses the trajectory — not retrieval.

**§9 (summarization as just a call).** Agree in principle. Pi already has summarization as a runtime feature independent of the tool: automatic compaction (`DEFAULT_COMPACTION_SETTINGS`: enabled, `reserveTokens: 16384`, `keepRecentTokens: 20000`; `shouldCompact()` at compaction.ts:267) plus `/compact`. A model-facing `call("Summarize…")` on *visible* material largely restates those on demand. Its case is the omitted material above, and nothing else.

**§11–13 (map/reduce, planning, synthesis).** Drop from the runtime. Once `call(targets, prompt)` exists these are prompt strategies. Nothing to build; the paper's own §30 says so.

**Do not build, for now.** Once §H lands, `call(targets, prompt)` has no case left. Drop §11–13 as runtime features regardless: they are prompt strategies.

*What happened instead:* `call` was built three weeks later, one level up — a tool that hands the task to an in-process child session (`2255abe30`), not a runtime `call(targets, prompt)` over chosen ids. §11–13 stayed out of the runtime exactly as recommended: hierarchy appears only as nested delegation the model asks for, bounded at depth 3 and drawn by the parent.

---

## E. Runtime and safety — paper §14, §18, §19, §20, §21

**Paper says.** Recursion needs a depth limit (`MAX_DEPTH = 2 or 3`); a call budget can supplement it later. Operations are exposed as ordinary tools. Tool visibility can be scoped so the child at max depth gets no `call`.

**Pi has.**

- Tools with `exposure: "model-only"` — the `context` tool is not exposed to scripts. `reachesTools: () => []` — it reaches no other tool. That is a user/model distinction the paper does not have.
- `promptGuidelines` on the tool definition: "Use `context` to drop failed attempts and dead ends…", "Call with `list` first to get entry ids", "Never edit the items of the request that is running now." Guidance the paper never considers.
- Off by default: `"defaultTools": ["+context"]` or `--tools`. The paper does not discuss rollout.
- `nested-tool-calls.ts`: `ctx.executeTool()` gives ids of the form `<calling id>/<n>`, events carry `parentToolCallId`, and `NESTED_CALL_LIMITS` caps counts and argument bytes.

**Gap — and this is the one piece that is genuinely new work.** Depth is not automatic for a `call`:

- `execute()` receives no depth parameter.
- `ctx.executeTool()` covers *tools*; a `call` made through a raw stream path is invisible to `NestedCallRecorder`.
- `NESTED_CALL_LIMITS` caps counts, not depth.

So the depth counter must be threaded by the tool itself — a parameter, or state keyed on the call chain. The paper is right that depth alone is enough for v1; it just does not say where the number lives.

**§21 (scoped tool visibility).** Partially relevant. Pi's exposure model is about what the *model* sees, not about restricting a child's tool set. If `call` runs a bare completion with no tools, the question does not arise — which is the simpler design and probably the right v1.

**Do.** Depth counter. Skip scoped child tool sets in v1: a `call` that returns text and holds no tools cannot recurse by itself.

*Shipped as (`me/context-call-return-tool`):* the depth counter exists (`MAX_DEPTH = 3`) but never reaches the model — depth is recorded per session manager in a module `WeakMap` before the child session is created, so a child cannot misreport its level and no tool parameter is spent on it. And the scoped-child-tool-set question did turn out to matter, answered by discovery rather than by policy: a child sees the extensions the running pi discovers (agent dir + project), **not** the parent's `-e` paths nor its built-ins — so `context` is absent in the child (`5884225d4`), while the parent's provider registrations are copied so a `llama.cpp` model works there (`b520e340d`).

---

## F. Product surface — paper §24, §25, §29, §30

**§24 (UI).** Paper: a user sees history and chooses *Keep / Summarize / Remove from context*, plus token usage and savings.

Pi has, per-entry user removal: `/tree` navigation (which reveals originals again because edits are branch-relative), `/compact`, and `/tree` rendering of `context_edit` entries as `context edit omit|replace <targetId>`. There is **no** per-entry user "remove from context" command; the slash-command list has `compact` and `tree` only.

The model-side equivalent is complete and is arguably the more interesting half: `list` shows state and tokens per item, and every edit reports `Tokens N -> M, freed K`.

**§25 (relationship to MemGPT/Letta).** The paper's positioning holds. Pi's delta is narrower than the paper's: Letta manages *memory blocks* with retrieval; pi manages *eviction of trajectory entries by id*, with the trajectory immutable and edits branch-relative. That is a smaller, more mechanical thing, which is why it was cheap to build.

**§29 (first implementation in Pi).** Written as a proposal for a new `ContextManager` layer. Reality: the layer already exists (`buildSessionProjection`, `projectContextEntry`), the tool is 348 lines, and §29's own warning — "the projection cannot blindly manipulate arbitrary raw messages" — is where the September commit and this one spent their design effort (the three validity rules in §B above).

**§30 (what v1 does not need).** Agree with the whole list. Pi's shipped subset is a strict subset of it.

**Do.** Optionally: a user-facing per-entry omit, mirroring the model's `omit`. Low value until the model-side tool has been used in practice — the model is the party under pressure.

---

## G. The trigger — a question the paper never asks

**Paper says.** Nothing. §3–4 give the eviction primitives; no section asks what makes the model reach for them. §19 covers exposing them as tools, not when to use them.

**The failure this causes.** A model spends a long session working out why a build fails, trying forty variations. It reaches the answer — one missing dependency in one config file. All forty attempts stay in front of it, roughly 60k tokens. It never cleans up. It keeps working with all forty in view, and its answers degrade as the session goes on, because it re-reads forty dead ends on every thought. No limit is crossed, so the automatic summary never fires.

**Verified: the model has no size signal today.**

- `system-prompt.ts` contains no reference to tokens, the context window, or compaction (zero matches).
- `getContextUsage()` (agent-session.ts:4464) computes the window and percentage from the session projection, corrected after a compaction because the last assistant usage reflects the pre-compaction size. It is rendered to the **user** in the TUI footer (footer.ts:143–162), and reachable by extensions through `ctx.getContextUsage()`. The model never sees it.
- `listResult` prints a token count per item and **no total**.

So the model's only route to its own size is summing per-item numbers out of a list it has to pay for.

**Decision: the number, and where it goes.** Add a total line to `list` output, reusing `getContextUsage()`:

```
Context: 90,120 tokens of 200,000 (45%) across 40 items.
```

Two lines in `listResult`. No new tool, no new primitive.

**Why the number alone is not enough.** In the trace above the model never asked. A number it *can* ask for does not make it ask. The trigger is the gap; the number is the payload once something triggers.

**The rule: keyed to the compaction threshold, not to a fixed percentage.** `shouldCompact(contextTokens, contextWindow, settings)` (compaction.ts:267) already decides when compaction fires, from `reserveTokens: 16384` and `keepRecentTokens: 20000`. A fixed percentage of the window is the wrong shape for the paper's own §28 niche: 45% of a 200k window is comfortable, 45% of an 8k window is already tight. Expressed against the threshold pi already computes, the rule adapts to the window for free, and it matches the stated aim — prune *before* the fallback fires.

**Order.**

1. Total line on `list`. Trivial; makes the number real.
2. A prune instruction keyed to the compaction threshold.
3. Per-turn visibility for the model — the user already has it in the footer. Only if 1 and 2 turn out not to fire in practice. Cost: one unprunable line in every request, and it interacts with prefix caching.

**Still open inside this.** What fraction of the distance to the threshold should fire the rule; and whether the fired rule should carry the `list` output with it, since pruning after a bare nudge costs a round trip the nudge did not pay for.

---

## H. Retrieval — search over the session, which the paper never considers

**Paper says.** Nothing. §25 positions the design against MemGPT/Letta precisely by *not* doing retrieval: no memory blocks, no search. The paper's only route to old material is that it is still in the projection.

**The case it misses.** A tool dumps a 500-line log early in a session. The model does not need it, drops it, freeing the space. Twenty steps later it needs one line from that log. It cannot get it: the log is gone from its view. Bringing it back to read one line puts 500 lines back into view for a turn.

**Search instead.** Retrieve X characters before and Y after a match, across the whole session — including material the model has dropped.

Why this beats an LLM call over dropped material:

1. **An order of magnitude cheaper.** A search returns a few hundred characters. A call re-reads the whole region and costs a full request.
2. **No understanding required.** A call only works on material someone read. Search retrieves by string — which is exactly the capability targeting omitted items was reaching for.
3. **Already reachable.** `ReadonlySessionManager` exposes `getEntries`, `getEntry`, `getBranch`, `getSessionFile`, so a tool can search in memory with no file parsing. `grep.ts` is the working-directory analogue; `previewOf` in `items.ts` already collapses text for display.

**The two are disjoint, not competing:**

| | Retrieval | Compression |
|---|---|---|
| Search over the session | yes — by string, over dropped material | no |
| `call` on visible items only | no | yes — but `replace` plus a written note already covers it |

So the consequence is not "restrict `call`" but "**do not build `call` in v1**." Restricted, it has no case. And the depth counter falls away with it.

**Caveats search needs:**

- **Bounded output.** Session files can be large. Cap matches and characters per hit, the way `bash` truncates and `NESTED_CALL_LIMITS` caps counts. The returned window enters the parent's context, so X/Y characters is a real budget decision, not a detail. **Decided in `8efabd28c`:** `MAX_SEARCH_MATCHES = 10` matched items, with `CONTEXT_BEFORE = 120` and `CONTEXT_AFTER = 240` characters around the match; a truncated call reports `Showing the first 10 of N matches.`
- **Active branch only.** Off-branch entries live in the file; searching them would surface material the model deliberately left. Restrict to the active branch — *including omitted entries*, since search is precisely the route to dropped material. (Since `566cbb326`, `list` hides omitted items by default, so "what `list` shows" is no longer an exact scope statement; the timeline records search as covering omitted material on the active branch.)
- **Editable kinds only** (`44cad9c5a`). `searchItems` skips items whose entry is not in `view.entryById`, which holds only the editable kinds, so compaction summaries, system messages, bash executions and branch summaries are listed read-only and are **not** searchable. Search matches an entry's own text (`entryText`), so a replaced item is found by its original content, not by its replacement, and tool-call arguments are not searched at all.
- **It reintroduces the retrieval axis** the paper deliberately excluded (§25). Worth saying in any revision: the paper's omission was a positioning choice, not a discovery, and search is cheaper than the primitive that was proposed to cover the same need.

---

## Scorecard

### Covered by pi, better than the paper specifies

1. **Provider-valid projection.** Three refusal rules (attempt-group expansion, no replace on assistant-with-tool-calls, no edit of the running request) plus a 20-target cap. The paper names the problem in §29 and stops.
2. **Reversibility that is actually reachable.** Append-only `context_edit`, last-edit-wins, branch-relative. The paper asserts "restorable" with no primitive.
3. **Cost accounting per operation.** `Tokens N -> M, freed K` on every edit, via `estimateProjectedContextTokens` reused from compaction. The paper has a depth limit and nothing else.
4. **A concrete local-LLM constraint the paper lacks.** `contextSchema` is a flat object, not a per-action union, because llama.cpp builds tool grammars from the schema and has no `anyOf` — a top-level `anyOf` made it send empty arguments. Cross-field rules moved to `execute()` as checked wire input. The paper argues for small local models in the abstract (§28); this is the kind of constraint that only exists there.
5. **Model vs user exposure.** `exposure: "model-only"`, `reachesTools: () => []`, off by default. Absent from the paper.

### Not covered, worth building

> All three shipped on 2026-12-08/09 (`8efabd28c`, `26f0df991`); the table is kept as the record of what was open. Search bounds were settled at 10 matches with a 120/240-character window; the prune fraction is 0.75 of the compaction threshold by default. See the timeline.

| Item | Source to reuse | Effort |
|---|---|---|
| Total token line on `context list` | `getContextUsage()` (agent-session.ts:4464) | Trivial |
| Prune rule keyed to the compaction threshold | `shouldCompact()` (compaction.ts:267) | Small |
| Search over the active session branch | `getEntries`/`getBranch`, `grep.ts` and `previewOf` as patterns | Small |

Deferred: `push` (its remaining use is injecting external facts), `call` and its depth counter and result-size cap (§H removes its case), and the per-action `details` shape (only needed once `call` exists). *Update 2026-12-16:* `call` and its depth counter shipped on `me/context-call-return-tool` as the `delegate` extension; `push` and the **result-size cap** did not — a `delegate` result is deliberately uncapped, and trimming it is left to the parent's own `context` tool.

### Not covered, deliberately dropped

1. **`mark` / `deleteMarked`.** Duplicated by `omit(targets[])`; the paper calls it sufficient for an initial implementation; it adds a "did the model remember to mark" failure mode.
2. **Map/reduce, parallel calls, agent graphs, planning.** §11–13 and §30 both say these are later and unnecessary. Once `call(targets, prompt)` exists they are prompt strategies. *Held:* they stayed prompt strategies — `delegate` runs one child at a time, blocking, with no parallel mode.
3. **Checkpointing the projection.** §16's speculative optimization; pi rebuilds per request.
4. **Scoped child tool sets.** §21; moot *as written*, because `call` was deferred when this was written. Not moot once `call` shipped: see §E — a child's tool set is whatever the running pi discovers, and the parent's built-ins are absent there.
5. **`call`.** Deferred, possibly dropped **at the time of this audit**. With search covering dropped-material retrieval, the only case left is compressing visible material — which `replace` plus a written note already covers. The runtime precedent (`completeSummarization`) stays available if that case ever reappears. *Built later, differently:* `2255abe30` (2026-12-13) made it a model-facing extension whose child context is constructed rather than selected, and whose transcript is discarded — the justification is isolation of work, which the search argument did not remove.
6. **The recursion depth limit.** Paper §14's main safety constraint. It exists only because `call` recurses; with `call` deferred there is nothing to bound. *Returned with `call`*: `MAX_DEPTH = 3`, recorded at the call.

### Not covered, and unaddressed in the paper too

1. **Prompt-cache cost of the main request.** Omitting a middle entry invalidates the provider's prefix cache, and the tool's `freed K` is gross, not net. On hosted models the invalidation can cost more than the tokens freed. On local models it applies too — llama.cpp keeps a per-slot prompt cache, and the test session measured it being broken: a mid-context omit forced a full re-prefill of everything after the edit (~18.5k tokens ≈ 83 s at ~230 t/s on an M4). The local cost is prefill time rather than cache-write pricing, but it is real. Measured in [context-tool-testing-notes.md](context-tool-testing-notes.md) §2, which corrects this point's earlier claim that local models have no cache to break. Worth stating, and worth reporting honestly.

   The *sub-call* side is settled and cheap: it runs in a **fresh** KV cache over a **constructed** context, so the parent's cache is untouched, the sub-call pays one full pass and keeps nothing. `completeSummarization` already forces `cacheRetention: "none"` with a fresh routing id. One model, one request, one result, back to the caller — **not a sub-agent**, so no child history accumulates and no session fork or usage-attribution machinery is needed beyond one number.

   *Update 2026-12-16:* what shipped is the **sub-agent** form — the `delegate` child is a real session with its own requests, its own compaction and its own history, discarded after the answer. The parent-side claim still holds (the child never touches the parent's prefix cache, and only the result text re-enters the parent); the "one request / no child history / one number" claims do not: a child runs a whole run, and usage attribution became the footer tally (`2a414a491`). See [context-call-return-timeline.md](context-call-return-timeline.md).
2. **The cost of `list` itself.** Listing a large session spends tokens to save tokens. With `PREVIEW_CHARS = 160` the list is bounded, but the model must call it before editing, so the first edit is never free.

---

## Open questions to think about

1. ~~May `call` target omitted entries?~~ **Resolved — see §H.** Neither. Search over the session branch covers dropped-material retrieval for no request and no reading, so `call` has no unique case left. Deferred, possibly dropped.
2. ~~What tells the model *when* to evict?~~ **Resolved — see §G.** Nothing does today; the model has no size signal at all (verified in §G). Answer: a total line on `list` from `getContextUsage()`, plus a prune rule keyed to the compaction threshold rather than a fixed percentage. Two sub-questions remain there: which fraction fires the rule, and whether the fired rule carries the `list` output with it.
Questions 3–5 below only matter if `call` is ever built; they are kept as the record of what to decide then.

3. **`call(targets, prompt)` vs `push` then `call`.** *Moot unless `call` is built.* The paper wants a constructed child context (§7); target selection makes that direct. If `call` takes targets, does `push` still earn its place, or does it exist only to carry `call`'s output? Given the output arrives as a tool result, `push`'s remaining use is injecting *external* facts — which may be a separate, simpler feature.
4. **Net reporting.** *Moot unless `call` is built.* Should a `call` report its own token cost next to the parent's `freed K`? Separately, should `freed K` be gross or net of the cache invalidation the edit causes — that half applies today, to `omit`.
5. **Where does depth live?** *Moot unless `call` is built.* A parameter the model can lie about, or runtime state? If runtime state, it must survive the tool's own re-entry, which `NestedCallRecorder`'s `parentToolCallId` chain gives for tools but not for raw calls.
6. ~~Does the model need `restore`?~~ **Resolved 2026-12-09 — built.** Storage supports it (another edit on the same id); `restore` shipped as an exposed action in `2de0ac555` (see timeline). Un-omitting is a same-id edit, and the tool exposes it.
7. **Should the paper's §0 claim be revised?** It says the contribution is the combination of four primitives. Pi's experience says the load-bearing piece is smaller: *addressable, edit-state-aware projection*. `list` + `omit` + `replace` shipped in 348 lines and are useful on their own. And the next thing is not `push` or `call` but two additions the paper never mentions — a size signal (§G) and search (§H). Search in particular covers, for no request, the case `call` was proposed for.

---

## Size comparison

| | Lines |
|---|---|
| Paper | 1,090 |
| Shipped subset at `066bb67cc` (`tool.ts` + `items.ts`) | 348 |
| Shipped subset at `93afdb5bb` (`tool.ts` 469 + `items.ts` 252 + `search.ts` 54) | 775 |
| Tests for it at `93afdb5bb` (759 extension + 474 suite) | 1,233 |
| `call`/`return`, as the `delegate` extension at `f8c4d1a43` (`index.ts` 886 + its own `README.md` 146) | 1,032 |
| Tests for it at `f8c4d1a43` (`delegate-extension.test.ts`, 69 cases) | 1,747 |

The gap is mostly paper §2, §10–13, §15–18, §26–31 restating the same idea. If the paper is revised toward pi's implementation, most of that goes.

---

# Handoff

This file lives in the llm-system-lab repo (`/Users/boucaron/dev/llm-system-lab/`), next to the primitives draft it compares against. It was moved here from outside the pi repo; nothing is staged or committed yet.

## Done

- Read the paper (`https://github.com/boucaron/llm-system-lab/blob/main/context-engineering-primitives.md`, 1,090 lines) and the two pi commits behind the shipped `context` tool: `466db0fec` on `origin/main` (projection layer) and `066bb67cc` on `me/context-projection-tool` (the tool itself). The commits after this audit — the post-tag surface and the `delegate` extension on `me/context-call-return-tool` — are recorded in [context-tool-timeline.md](context-tool-timeline.md) and [context-call-return-timeline.md](context-call-return-timeline.md).
- Wrote this document: sections A–H walk the paper's §0–31 against pi's implementation, marking covered / not covered / better in pi / build vs drop.
- Resolved two open questions:
  - **Q1 — may `call` target omitted entries?** Neither. Search over the session branch covers dropped-material retrieval for no request and no reading, so `call` has no unique case (§H).
  - **Q2 — what tells the model when to evict?** Nothing does; the model has no size signal anywhere today. Answer: a total line on `list` from `getContextUsage()`, plus a prune rule keyed to `shouldCompact()` rather than a fixed percentage (§G).
- Verified facts used throughout: `system-prompt.ts` carries no size signal; `getContextUsage()` is rendered to the user only; `listResult` prints per-item tokens with no total; `projectContextEntry` returns `[]` for `replacement: null` so omitted entries stay targetable.

**No code was changed. No files were staged or committed.**

## Remaining — no work started

> **Superseded by [context-tool-timeline.md](context-tool-timeline.md):** every row of the build table below shipped on 2026-12-08/09 (`8efabd28c`, `26f0df991`, `2de0ac555`, `566cbb326`), and `restore` (Q6) was built in `2de0ac555`. Kept as the record of what was open when this handoff was written.

Build (nothing begun):

| Item | Source to reuse | Effort |
|---|---|---|
| Total token line on `context list` | `getContextUsage()` (agent-session.ts:4464) | Trivial |
| Prune rule keyed to the compaction threshold | `shouldCompact()` (compaction.ts:267) | Small |
| Search over the active session branch | `getEntries`/`getBranch`, `grep.ts` and `previewOf` as patterns | Small |

Deferred: `push`, `call`, its depth counter, its result-size cap, the per-action `details` shape. Dropped: `mark`/`deleteMarked`, map/reduce and orchestration, projection checkpointing, scoped child tool sets.

> *Update 2026-12-16:* `call` and its depth counter were built on `me/context-call-return-tool` as the `delegate` example extension (`2255abe30` → `f8c4d1a43`); `push`, the result-size cap and the per-action `details` shape are still unbuilt — a `delegate` result is uncapped by design. The child-tool-set row moved from "dropped" to "answered by discovery": see §E and [context-call-return-timeline.md](context-call-return-timeline.md).

Open decisions:

1. §G — which fraction of the distance to the compaction threshold fires the prune rule, and whether the fired rule carries the `list` output with it.
2. §H — bounds for search: max matches, characters per hit, X/Y window size. *Decided: 10 matches, 120 characters before and 240 after (`search.ts`).*
3. Q6 — does the model need `restore`, or is it noise in the action enum?
4. Q3–Q5 — moot unless `call` is ever built; kept as the record of what to decide then. *Built 2026-12-13; the decisions taken were:* the child's runtime is fresh but the parent's **provider registrations are copied** in (`b520e340d`), credentials still come from the agent dir's `auth.json`; **one child at a time**, blocking, same cwd as the parent; usage reported through the footer tally rather than the parent's own accounting.

If implementation starts, the repo is `packages/coding-agent` on branch `me/context-projection-tool` (continued on `me/context-call-return-tool`; fork-only context docs in `packages/coding-agent/docs/psi-context.md`, fork changelog in `PSI-CHANGELOG.md`); run `npm run check` after code changes, and `test/suite/harness.ts` + the faux provider for suite tests.