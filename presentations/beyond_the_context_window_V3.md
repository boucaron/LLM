---

# Beyond the Context Window

## Decoupling Session Size from Context Size in LLM Agents

**Model dynamic context control**

## Julien BOUCARON · 16 December 2026

github.com/boucaron/llm-system-lab

---

# What if an agent could keep working after its window filled?

A coding session accumulates more than any one request can hold:

- Instructions, files read, commands run
- Tests failed, hypotheses abandoned
- Decisions taken and later revised

The harness then decides what stays visible. Today that decision is made by the harness alone.

---

# Five terms, five different things

**LLM** — reasons over the information available to it.

**Harness** — runs tools, stores the session, builds each request.

**Session** — accumulated history of the work; append-only here.

**Context** — what a particular request exposes; bounded by the window.

**Projection** — the per-request view of the session history.

Changing the projection changes what the model sees without rewriting the session.

---

# The constraint

## Sessions grow. Context windows don't.

In most harnesses the two are coupled: a request replays more and more of the session, so context grows with it until something must give — truncation, compaction, or a new session.

Separating them adds one degree of freedom: retain everything, expose only what the current computation needs.

---

# Context as a working set (§2)

The question changes from *can the whole history fit?* to *which parts does this request need?*

- **Selection** — build the context from relevant entries, not by replaying everything.
- **Progressive disclosure** — keep summaries and pointers; retrieve detail when needed.
- **Reversibility** — leaving the active context does not mean deleting it.

---

# Retention versus visibility (Table 1)

| | Retention | Visibility |
| --- | --- | --- |
| Describes | what the session preserves | what a request exposes |
| Changed by | appending events | changing the projection |
| Constraint | storage, retention policy | window capacity |
| Cost of change | persistence | context build, cache invalidation |

Information can leave the context without leaving the session.

---

# What harnesses do today (§1, §4)

**Compaction** — summarize history at a threshold, then continue in the same session.

**Task handoff** — write a checkpoint, start a new session from it.

**External notes** — keep selected material in files the model reads later.

All three are useful. All three treat context pressure as a problem of compressing, transferring or rebuilding the working state.

---

# Three approaches (Table 2)

| | Compaction | Handoff | Dynamic control |
| --- | --- | --- | --- |
| Session | same | new | same, retained |
| Context | summarized | rebuilt | projected |
| Knowledge | compressed | transferred | in the session |
| Retrieval | summary / record | ledger / reload | search, restore |
| Main operation | summarize | transfer work | manage visibility |

The window bounds one request; it does not bound the session.

---

# What is actually new (§3, §4)

The operations are not individually new — summarization, retrieval, removal all have precedents (MemGPT/Letta, LLMLingua and AutoCompressor, RAG, StreamingLLM/H2O/Infini-attention).

Two things distinguish this approach:

- **Who manages visibility** — the model, through tool calls, not only the harness threshold.
- **Whether changes are reversible** — edits append to an append-only log.

---

# Design: an immutable log and a materialized view (§5)

```mermaid {scale: 0.7}
flowchart LR
    L["SESSION<br/>append-only event log"] --> P["PROJECTION<br/>rebuilt per request"]
    P --> M["MODEL<br/>reasons, acts"]
    M -->|"omit / replace / restore: appended edits"| L
```

Eviction does not mutate history. It appends an edit saying entry *i* is no longer visible; restoring appends the opposite edit.

---

# Addressability: how the model names what to drop (§5)

**Marker scopes** — mark a point, later delete everything since it. Simpler, but requires anticipating what will be discarded; if the model forgets, the material stays.

**Explicit ids** — list entries with id, kind, token count and preview, then name the ids. Explicit, inspectable, and each edit can be checked.

The implementation chose explicit ids.

---

# Validity rules: editing a conversation (§5)

- **Attempt groups** — a tool result and the call that produced it move together; one without the other is a malformed request.
- **No orphaned calls** — replacing an assistant message whose calls still have results is refused: "omit that attempt instead".
- **The running request is frozen** — the request invoking an `omit` always stays in its own projection. No empty-context fiction.

Plus operation caps: no single call rewrites the whole projection.

---

# When to evict (§5)

A model given the ability will not necessarily use it. Two small additions, no new primitives:

- A total line in the listing: `Context: 18,057 of 120,064 tokens (15%)`.
- A nudge at a fraction of the **compaction threshold**, shipped default **0.75** — not a fixed share of the window, since 45% of 200k is comfortable and 45% of 8k is not.

Whether the model manages its projection unprompted is an empirical question, tested by neither run in §7.

---

# The `context` tool: six actions (Table 3)

| Action | Reads | Does |
| --- | --- | --- |
| `size` | context | tokens in projection vs window |
| `list` | context | id, kind, edit state, tokens, preview; paged |
| `omit` | context | removes named entries from the projection |
| `replace` | one item | substitutes shorter text |
| `restore` | context | reverses an omission or replacement |
| `search` | session | finds text, including omitted entries |

Inspect, edit, retrieve — the session stays intact.

---

# Small and bounded (§6)

On the cited branch: **775 lines** of source for the six-action surface, **1,233** lines of tests; the first three actions alone shipped in 348.

Caps on every operation:

- `omit` at most **128** targets, `restore` at most **32**, `replace` one target
- `list` returns at most **32** items per call
- replacement text capped at **10,000** characters

---

# What the tool cannot manage (§6)

- **Read-only kinds** — system entries, compaction summaries, bash executions, branch summaries can be listed but not edited: a floor under the projection.
- **Search scope** — editable entry kinds only; tool-call arguments are not searched, and a replaced item is matched by its original text.

The tool gives access to retained history. It is not a general search over every part of the session.

---

# Delegation: result passing, not history passing (§6)

The `delegate` extension runs a task in an in-process child session.

- The child gets its instruction only — never the parent's transcript, and no parent entry ids to address.
- It returns its **answer**, not its trajectory; its tool calls stay out of the parent's context.
- Depth capped at **3**, enforced by the runtime before the child is created.
- Blocking: `--parallel 1` means one slot, one KV cache, so a second request would queue behind the first.

Open limit: the returned text is **uncapped**. The expectation steers it; nothing enforces a length.

---

# Where the numbers come from (§7)

| | |
| --- | --- |
| Machine | Apple M4, 24 GiB unified, macOS 27.2.1 |
| Harness | pi 1.10.0, branch `me/context-call-return-tool` @ `aaffad6fe` |
| Engine | llama.cpp 1.1.1-dev build 12992, commit `a274a3948` |
| Model | Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS, ngram draft Q8_0 |
| Window | `--ctx-size 120000`, KV q4_0, `--parallel 1` |
| Prefill | 190–237 tokens/s (4.2–5.2 ms/token) |

One machine, one model family, one local runtime.

---

# A session longer than its window (§7)

- **533k** input tokens accumulated across requests
- live context at the reported point: **24.9%** of the 120k window
- cache-read rate **99.9%**

Not one large eviction: the projection evolved during the work, with middle-session material no longer in the active context.

The cache figure is an observation about that run and runtime — not evidence that processing the history was free.

---

# One session under load (§7)

**58.7 hours**, 2026-12-13T10:09Z → 2026-12-15T20:52Z, one session id, no restart; work completed and pushed as `70b147f6d`.

| | |
| --- | --- |
| Log entries | 7,531 JSONL (9.5 MB) |
| Assistant turns / user messages | 1,881 / 275 |
| Cumulative uncached input | 2,815,351 tokens |
| Output tokens | 906,484 |
| Cache reads | 103,858,158 |
| Largest reported context | 99,244 of 120,000 |

Cumulative uncached input over peak request size: **28.4**.

---

# How much the mechanism was used (§7, Table 4)

**Tool calls (1,734)** — bash 1,110 · edit 231 · read 199 · **context 167** · write 27

**Context edits (3,637)** — `omit` **3,633** · `restore` **4**

These counts show the mechanism was exercised repeatedly during real work. They do not measure the value of each omission.

---

# Context stayed bounded turn after turn (§7, Table 5)

Reported context size per turn, n = 1,880 of 1,881 assistant turns:

| | |
| --- | --- |
| minimum | 6,446 |
| median | 57,745 |
| p90 | 79,510 |
| maximum | 99,244 |
| turns above 60k / 80k | 841 / 175 |

One turn reported no context: `aborted`, empty content, every usage field zero.

---

# What that session does not show (§7)

- **Omission volume** — the log counts omissions, not their token size; no aggregate volume removed can be derived.
- **Value of restoration** — 4 restores against 3,633 omissions says little was explicitly restored, not that nothing was lost.
- **Monetary cost** — local inference, zero reported cost: no dollar claim.
- **Generality** — one session, one task, one model; operation over time, not reliability.
- **Independence** — the omit records come from the harness itself.

---

# Forced eviction: two live runs (Table 6)

| Share of window | Before | After |
| --- | --- | --- |
| Run 1 (71%) | 85,037 | 18,057 (15%) |
| Run 2 (63%) | 75,917 | 12,180 (10%) |

Run 1 began near **82% of the compaction threshold**; one omitted pull-request diff accounted for 12,835 tokens. Run 2 removed **94 items in a single call** and kept working.

Both were operator-requested: capability demonstrated, not autonomous selection. Two structural floors: the running request stays visible, read-only entries remain.

---

# The cost of an eviction (Table 7)

llama.cpp picks reusable state by longest-common-prefix. A mid-context edit keeps the prefix reusable and re-prefills everything after the edit point.

| Request | Tokens re-evaluated | Time |
| --- | --- | --- |
| after the first mid-context edit | 18,562 | 83.0 s |
| after the second | 12,112 | 63 s |

Paid once each. Whether it pays off depends on what follows the edit — which §7 does not measure.

---

# One episode from the session that wrote this paper (Appendix)

At the operator's request, the agent listed **405** items with ids and token costs, then selected **109** in a single call — completed tool results and the turns that produced them.

Reported context: **60,618 → 18,882 tokens**, freeing **41,736**.

No cache measurement accompanied it: nothing is claimed about how that eviction affected the cached state. The operator asked; the model chose what to remove and issued the call.

---

# The session behind the paper (Appendix)

Tally maintained while writing:

```
↑196k ↓122k R6.2M CH99.9% 34.9%/120k (auto)
Qwen4-35B-A3B-ISTA-IQ3_XXS_WRITE • high
delegations 24 • ↑782k ↓557k • 12M cache
```

Twenty-four delegations that returned answers, not trajectories. The paper was written in a session whose accumulated work exceeded what any request needed — an instance of result passing, not a measurement of delegation cost or quality.

---

# A cost model, stated as a framework (§8)

Edit at position *p* in a prompt of *N*: re-prefill the suffix, `N − p`. If the edit removes `Δ` tokens and *k* requests follow:

**(N − p) / r** one-time re-prefill  vs  **k · Δ / r** potential savings

Break-even ≈ **k > (N − p)/Δ**, at rate *r*.

A framework for reasoning, not a measured cost equation. The saving side is unmeasured here; hosted providers add cache-write and cache-read pricing.

---

# What is not measured (§7)

- **Autonomous selection** — both eviction runs were operator-requested.
- **Task quality** — no benchmark against compaction or handoff; token counts do not establish it.
- **Delegation** — implemented, not evaluated: no input-to-result ratio, no child cache behaviour.
- **Scale** — one machine, one model family, one local runtime; the long session is a single observation.

---

# Limitations of this report (§8)

- **Token estimation** — `freed` comes from the tool's own estimator and can differ from provider counts; provider prompt usage is the reliable figure.
- **Search scope** — editable kinds only, an implementation limit rather than a property of projection management.
- **Delegated return size** — an answer re-enters the parent context with no enforced bound.
- **Independence** — harness, tool and measurements by one author; read as an implementation report, not a comparative evaluation.

---

# Three experiments to run next (§8)

1. **Organic pruning** — long session, nudge on, no operator instruction: does the model edit its projection, when, and does it later restore?
2. **Projection vs compaction vs handoff** — a reproducible task suite: success, input/output tokens, latency, context over time.
3. **Delegation cost** — tokens sent to children against answer size, cache share of child prompts, parent growth with and without delegation.

The instrumentation exists; the runs remain to be done.

---

# Outlook: three directions (§9)

**The model manages its own context** — measure, decide, omit, retrieve again when the decision was wrong. The forced runs exercise part of this loop under instruction.

**Transform instead of remove** — keep a compressed representation visible while the original stays in the log; progressive disclosure with an id as the pointer.

**Training for it** — the log records context-tool calls and arguments: a starting point for studying, or teaching, the behaviour.

---

# The claim, stated narrowly

The session is accumulated history. The context is what one request sees. Separating them gives the model control over its own working set.

This is **a capability demonstration**:

- not a claim that one strategy beats another
- not a replacement for compaction, handoff or notes
- feasibility and operational cost measured; task benefit not yet measured

---

# Links and references

- **Implementation:** github.com/boucaron/pi — branch `me/context-call-return-tool`
- **Harness:** pi.dev · **Engine:** llama.cpp @ `a274a3948`
- **Lab:** github.com/boucaron/llm-system-lab
- Cited: MemGPT, Letta; LLMLingua, AutoCompressor; RAG; StreamingLLM, H2O, Infini-attention; YaRN, Gemini 1.5; Lost in the Middle; Anthropic prompt caching; OpenHands

## Questions?