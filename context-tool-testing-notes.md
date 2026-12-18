# Context tool testing notes

> **Summary.** Three measurements of the `context` tool in practice. (1) A live pi session pruned end-to-end with the tool itself: 85,037 tokens (71%) down to 18,057 (15%), with a verbatim trace of an "omit all tool calls" exchange. (2) A llama.cpp server log showing the real cost of mid-context eviction: breaking the prompt cache forces a full re-prefill of everything after the edit (~83 s for ~18.5k tokens on an M4). (3) A second pruning session under the current caps (75,917 → 12,180 tokens), where one `omit` call does the job the 20-target cap forced into splits. Takeaway: the model can see, evict, retrieve, and undo its own memory — the session file is the memory.

*Jargon used across the six context documents is defined in [context-glossary.md](context-glossary.md).*

Companion to [context-primitives-vs-pi.md](context-primitives-vs-pi.md) and [context-tool-timeline.md](context-tool-timeline.md). Two test areas: a live session pruned with the `context` tool itself, and a llama.cpp backend where the pruning's cost is visible in the server log. Both areas measure the **projection half only** — the call/return half that landed later on `me/context-call-return-tool` has no measurements yet, see §4.

## 1. Live session pruning (2026-12-09, `me/context-projection-tool`, pi itself driving the tool)

Deliberately aggressive stress test, not organic usage: a development session was pushed to remove content it judged unneeded, then pushed further — "omit all the tool calls" — to watch how the tool behaves under maximal pruning pressure. Session of ~200 items pruned end-to-end with `list`/`size`/`omit`/`replace`:

- Started at **85,037 of 120,064 tokens (71%)** — already ~82% of the compaction threshold (103,680 tokens), so the prune nudge was firing from the start. The configured firing point is **0.75** of the threshold by default (`contextPruning.fraction` in `settings-defaults.ts`; configurable, with a fixed-token budget as the alternative rule). The "80%" figure is the observed level at first notice, not the configured fraction.
- Progressive `omit` on finished work (12 → 15 → 48 → 73 targets across calls, group expansion adding the issuing assistant entries each time): 85k → 68.7k → 65.8k → 26.4k → 17.3k.
- `replace` on the biggest remaining prose (four entries, 1,957/1,601/1,121/953 tokens): freed **10,021**, projection 20,364 → 13,036. (The `freed` figure is the projection estimator's number, not the projection delta — 20,364 − 13,036 = 7,328; same estimator drift documented below. The next `size` is the authoritative count.)
- Final `size`: **18,057 of 120,064 (15%)**, no nudge. Everything visible was user messages and prose conclusions; all tool traffic omitted but restorable by id, text still findable via `search`.

Observations worth keeping:

- **The nudge tracks the real count down.** It fires from `getContextUsage()` (provider-corrected), so it disappears as soon as edits bring the provider-side count below the threshold — verified live, twice.
- **Estimator drift is real but not systematic.** One replace reported `freed 10,434` for a 989-token entry (the projection estimator's "before" number); later replaces in the same session reported freed amounts matching the entry's actual size (1,034 and 902 vs 1,121 and 953). Treat single-edit "freed" numbers as approximate; the authoritative count is the next `size` call.
- **`list` bounding works under load.** A 262-item session lists with `size: 50` in bounded output; the uncapped version would have dumped every line. `size` (one line, ~10 tokens) is the cheap probe between edits. *(Since `ae2849a16` the cap is 32 items and `list` pages with `offset`/`kind`, so that same session is now several paged calls rather than one large one — each cheaper, the batch costing more round trips.)*
- **Cost of the tool itself**: the big `list` calls in this session were themselves 1,600–5,000 tokens — the largest single items in the session. Budget one list per edit batch, not per edit.

### What the exchange actually looked like

The "omit all the tool calls" step, verbatim — user request, the model's reasoning, its tool calls and their outputs, and its report back. This is the whole interaction; nothing was edited out:

> **User:** ok now ommit all the tool calls, because we can do it and we dont need those anymore

> **Model (reasoning):** User's request: omit all tool calls in this session. Since it's been rebuilt and the tests pass, the build/test output and tool results are no longer needed. The current turn's invocation is in progress — this turn's tool calls can't be omitted (in progress). The previous turn's invocation … those belong to the completed turn immediately preceding this one.
>
> I need their IDs. The last list (size 50) was from before the replace/pull/merge turn. Tool calls since then: list(size 50), 4 replaces, git status, switch+merge, rg, read, edit, git add/commit, rg+git status, vitest, rg generate-models, generate:models, vitest rerun, git status, npm build, ls. Quite a lot. Need a new list to get the IDs — this list will be large (about 45+ items shown). Run list size 100 includeOmitted false, then omit the tool result entries (results expand into groups anyway — omitting a result ID will also drag in the assistant entry, so just target the tool_result IDs).
>
> Actually it's simpler: omit the tool_result entries. Each tool result ID expands into the assistant entry that issued it. So targeting only the result IDs covers the group.
>
> The list will contain these as 600-1200 token results... the list itself becomes context too. Well, it's a necessary cost. Run list size 100.

**Call:** `context { action: "list", size: 100 }`

```
Context: 40772 of 120064 tokens (34%), 79292 free, across 262 items.
Context items:
96b7b008 user [projected] 79 tokens | Read the last section of HANDOFF-context-tool.md on branch me/context-projection-tool and finish what remains: resolve the one info npm run check …
3eac3bcf assistant [projected] 392 tokens | Done. Both remaining items from the handoff are resolved: …
0245fcba user [projected] 2 tokens | commit
…
```

*(89 further item lines omitted here for length; the model saw all of them.)*

> **Model (reasoning):** Omit all tool_result entries in completed turns (excluding those in progress). Tool result ids: 5d3c6849, b56044f3, 45480631, 3946ef5f, 88a0fe09, 0451dcd7, b43e1c45, d5885b67, 4ccc5e86, 85768c76, 04a225ae, 7455b8fe, 7e7139b0, 7f320dcc, 093f8e05, 4da15521, 8671916c, 6230405d, 24be7434, 8fd28ef1, 69c1baab, ac2bbe0d, 9c6735d3, 30c9233b, d603ab77. That's 25 results. Excluding the context tool calls of this turn … in progress. Max 20 targets per call. Split into 2 calls: 13 + 12.

**Call:** `context { action: "omit", targets: [13 ids] }`

```
Omitted 24 items: 5dc782a5, 5d3c6849, 5a561232, b56044f3, 39705bc4, 45480631, bef8d01d, 3946ef5f, 48eb0adf, 88a0fe09, 2d1a85b0, 0451dcd7, b43e1c45, d5885b67, e65e7865, 4ccc5e86, 5f744512, 85768c76, e773b00a, 04a225ae, d519cbaa, 7455b8fe, 0f362269, 7e7139b0
Tokens 45740 -> 20965, freed 24775
```

**Call:** `context { action: "omit", targets: [12 ids] }`

```
Omitted 24 items: 067b2f7a, 7f320dcc, 6b9cb8d9, 093f8e05, d6f4b92f, 4da15521, d8484261, 8671916c, 97439205, 6230405d, 2ccfa3d4, 24be7434, c17f58f2, 8fd28ef1, 0304de5d, 69c1baab, b66260b8, ac2bbe0d, d6a7aa3d, 9c6735d3, d30a3543, 30c9233b, a5b4515a, d603ab77
Tokens 24626 -> 15271, freed 9355
```

**Call:** `context { action: "size" }`

```
Context: 18057 of 120064 tokens (15%), 102007 free, across 268 items.
```

> **Model (report):** Omitted all remaining tool calls: two calls, 25 results, expanding to 48 entries (each result drags its issuing assistant message), freeing **34,130 tokens** (24,775 + 9,355). Projection is now 15,271 tokens.
>
> Note: one entry came along that wasn't strictly a tool call — d6f4b92f, my CHANGELOG-conflict analysis assistant message, because the group expansion pulls the assistant entry that issued the edit call. Its conclusions survive in my merge summary message, so that's fine.
>
> Current state: 18057 of 120064 tokens (15%), 102007 free, across 268 items — no nudge. What remains visible: user messages and my prose messages (summaries, explanations, demo outputs); the big pull diff result alone was 12,835 tokens and is now omitted.

What this trace shows that the summary bullets above do not: the model **plans before acting** (identifies which entries are prunable, knows the 20-target cap, splits the calls), **pays the list cost knowingly** ("the list itself becomes context too… it's a necessary cost"), **reports honestly** (flags the one non-tool-call entry caught by group expansion instead of hiding it), and **verifies with the cheap probe** (`size`, not another `list`).

> **Numbers in the trace are from 2026-12-09 and are kept verbatim.** Two of them have since changed: the omit cap is **128** (`1d7ed1b17`), so the 13 + 12 split the model planned would now be one call, and `list` caps at **32** items with `offset`/`kind` paging (`ae2849a16`), so `size: 100` no longer returns 100 lines. §3 repeats the same job under the current caps.

## 2. llama.cpp backend: omitting mid-context forces a re-prefill (Mac M4, Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS, 120k window)

Server log from a session running pi with the context tool on a llama.cpp server (single slot; leading numbers are the server's own clock). The two full re-prefills after `release` lines are the cost of mid-context eviction:

```
[50405] 3060.21.831.459 I slot print_timing: id  0 | task 357158 | prompt eval time =   18995.80 ms /  4501 tokens (    4.22 ms per token,   236.95 tokens per second)
[50405] 3060.21.831.462 I slot print_timing: id  0 | task 357158 |        eval time =   17130.86 ms /  468 tokens (   36.68 ms per token,    27.26 tokens per second)
[50405] 3060.21.831.462 I slot print_timing: id  0 | task 357158 |       total time =   36126.66 ms /  4969 tokens
[50405] 3060.21.831.462 I slot print_timing: id  0 | task 357158 |    graphs reused =     351613
[50405] 3060.21.831.462 I slot print_timing: id  0 | task 357158 |   graph reallocs =          0    /     0        (same size) / (changed size)
[50405] 3060.21.832.261 I slot      release: id  0 | task 357158 | stop processing: n_tokens = 45739, truncated = 0
[50405] 3060.21.852.165 I slot       select: id  0 | task -1 | selected slot by LCP similarity, f_sim_best = 0.429 (> 0.100 thold), f_keep = 0.230
[50405] 3060.21.854.784 W srv         alloc:  - making room for prompt cache entry, removing oldest entry (size = 1534.227 MiB)
[50405] 3060.23.631.164 I slot launch_slot_: id  0 | task 357630 | processing task, is_child = 0
[50405] 3060.29.999.737 I slot print_timing: id  0 | task 357630 | prompt processing, n_tokens =   2048, progress = 0.33, t =   6.37 s / 321.58 tokens per second
[50405] 3060.38.495.839 I slot print_timing: id  0 | task 357630 | prompt processing, n_tokens =   4096, progress = 0.41, t =  14.86 s / 275.55 tokens per second
[50405] 3060.47.119.349 I slot print_timing: id  0 | task 357630 | prompt processing, n_tokens =   6144, progress = 0.49, t =  23.49 s / 261.58 tokens per second
[50405] 3060.55.940.553 I slot print_timing: id  0 | task 357630 | prompt processing, n_tokens =   8192, progress = 0.58, t =  32.31 s / 253.55 tokens per second
[50405] 3061.04.772.508 I slot print_timing: id  0 | task 357630 | prompt processing, n_tokens =  10240, progress = 0.66, t =  41.14 s / 248.90 tokens per second
[50405] 3061.06.988.502 I slot print_timing: id  0 | task 357630 | prompt processing, n_tokens =  10556, progress = 0.67, t =  43.36 s / 243.47 tokens per second
[50405] 3061.15.618.155 I slot print_timing: id  0 | task 357630 | prompt processing, n_tokens =  12216, progress = 0.74, t =  51.99 s / 234.98 tokens per second
[50405] 3061.18.570.134 I slot print_timing: id  0 | task 357630 | prompt processing, n_tokens =  12935, progress = 0.77, t =  54.94 s / 235.44 tokens per second
[50405] 3061.26.955.958 I slot print_timing: id  0 | task 357630 | prompt processing, n_tokens =  14983, progress = 0.85, t =  63.32 s / 236.61 tokens per second
[50405] 3061.36.520.963 I slot print_timing: id  0 | task 357630 | prompt processing, n_tokens =  17031, progress = 0.94, t =  72.89 s / 233.65 tokens per second
[50405] 3061.41.497.775 I slot print_timing: id  0 | task 357630 | prompt processing, n_tokens =  18046, progress = 0.98, t =  77.87 s / 231.76 tokens per second
[50405] 3061.44.203.615 I slot print_timing: id  0 | task 357630 | prompt processing, n_tokens =  18558, progress = 1.00, t =  80.57 s / 230.33 tokens per second
[50405] 3061.50.467.004 I slot print_timing: id  0 | task 357630 | n_gen =    100, tg =  26.05 t/s, tg_3s =  26.31 t/s
[50405] 3061.52.380.495 I slot print_timing: id  0 | task 357630 | prompt eval time =   83035.20 ms / 18562 tokens (    4.47 ms per token,   223.54 tokens per second)
[50405] 3061.52.380.497 I slot print_timing: id  0 | task 357630 |        eval time =    5714.12 ms /  145 tokens (   39.68 ms per token,    25.20 tokens per second)
[50405] 3061.52.380.498 I slot print_timing: id  0 | task 357630 |       total time =   88749.31 ms / 18707 tokens
[50405] 3061.52.380.498 I slot print_timing: id  0 | task 357630 |    graphs reused =     351754
[50405] 3061.52.380.499 I slot print_timing: id  0 | task 357630 |   graph reallocs =          0    /     0        (same size) / (changed size)
[50405] 3061.52.381.667 I slot      release: id  0 | task 357630 | stop processing: n_tokens = 24625, truncated = 0
[50405] 3061.52.405.113 I slot       select: id  0 | task -1 | selected slot by LCP similarity, f_sim_best = 0.640 (> 0.100 thold), f_keep = 0.469
[50405] 3061.52.406.578 W srv         alloc:  - making room for prompt cache entry, removing oldest entry (size = 1368.597 MiB)
[50405] 3061.52.445.632 I slot launch_slot_: id  0 | task 357788 | processing task, is_child = 0
[50405] 3062.00.693.413 I slot print_timing: id  0 | task 357788 | prompt processing, n_tokens =   2048, progress = 0.44, t =   8.25 s / 248.31 tokens per second
[50405] 3062.10.976.510 I slot print_timing: id  0 | task 357788 | prompt processing, n_tokens =   4096, progress = 0.56, t =  18.53 s / 221.04 tokens per second
[50405] 3062.21.152.638 I slot print_timing: id  0 | task 357788 | prompt processing, n_tokens =   6087, progress = 0.67, t =  28.71 s / 212.04 tokens per second
[50405] 3062.31.916.284 I slot print_timing: id  0 | task 357788 | prompt processing, n_tokens =   8135, progress = 0.78, t =  39.47 s / 206.10 tokens per second
[50405] 3062.42.668.656 I slot print_timing: id  0 | task 357788 | prompt processing, n_tokens =  10183, progress = 0.89, t =  50.22 s / 202.76 tokens per second
[50405] 3062.50.941.684 I slot print_timing: id  0 | task 357788 | prompt processing, n_tokens =  11596, progress = 0.97, t =  58.50 s / 198.24 tokens per second
[50405] 3062.53.152.410 I slot print_timing: id  0 | task 357788 | prompt processing, n_tokens =  12108, progress = 1.00, t =  60.71 s / 199.45 tokens per second
[50405] 3062.56.844.771 I slot print_timing: id  0 | task 357788 | prompt eval time =   63497.31 ms / 12112 tokens (    5.24 ms per token,   190.75 tokens per second)
[50405] 3062.56.844.774 I slot print_timing: id  0 | task 357788 |        eval time =     901.47 ms /   26 tokens (   36.06 ms per token,    27.73 tokens per second)
[50405] 3062.56.844.777 I slot print_timing: id  0 | task 357788 |       total time =   64398.79 ms / 12138 tokens
```

**What it shows.** llama.cpp keeps per-slot prompt caches and selects a slot by LCP (longest common prefix) similarity. An `omit` or `replace` in the *middle* of the history breaks the prefix at the edit point: everything before the edit is still reusable, everything after must be re-prefilled. The second request re-evaluated 18,562 tokens (~83 s at ~230 t/s on M4); the third re-evaluated 12,112 (~63 s). `graphs reused` climbs and `graph reallocs` stay 0 — the compute graph is fine; the KV state is what was lost.

**Cost model, measured.** On this hardware, re-prefill runs at roughly **190–235 tokens/second**. So:

- Omitting a mid-context region costs one prefill of everything after it: ~18k tokens ≈ 80 s once, against the freed tokens' value on every subsequent request.
- Edits near the *end* of the history (the common case — pruning this session's own recent turns) invalidate little: the `f_keep` values (0.23, 0.47) show how much prefix survived.
- Compaction costs the same kind of re-prefill (the summarized history is a new prefix), but fires rarely. Progressive eviction is many small invalidations; the trade is real and the log makes it concrete.

**Correction to the companion document (applied 2026-12-10).** §"unaddressed" originally claimed "on local models there is no cache to break"; the companion now carries the corrected statement. Wrong as stated: llama.cpp has a slot prompt cache, and this log shows it being broken. The correct statement: hosted providers cache differently (prefix caches billed per read/write), but a local llama.cpp server also caches — the invalidation cost applies locally too, at prefill speed rather than at cache-write pricing.

**Sessions longer than the window.** The same session's pi footer reads:

```
↑533k ↓64k R6.0M CH99.9% 24.9%/120k (auto)
```

(footer.ts: cumulative input tokens ↑, output ↓, cache reads R, cache-hit rate CH, then current context usage vs window.) The session has fed **533k input tokens** through a **120k window** — over 4× the window — while the live context sits at **24.9%**, because projections omit the dead middle. With 99.9% cache-hit reads, the repeated prefix is reused instead of re-paid. Eviction is what makes "session longer than context" a non-problem: the window bounds one request, not the session.

## 3. Pruning under the current caps (2026-12-13, `me/context-projection-tool` at `93afdb5bb`)

The same forced-pruning test as §1, run after the cap raise and `list` paging landed. The session was a working session on the branch itself — reading a handoff, running checks and tests, committing — so the growth was organic even though the pruning was not.

- Started at **75,917 tokens**. One `omit` call naming the earlier turns' tool-result ids dropped **94 items** (each result expanding to its issuing assistant entry): 75,917 → **18,085**, reported `freed 57,832`. Under the 20-target cap this was the job of §1 — several split calls; here it was one.
- Working resumed and the context grew back to 26,381 across the checks and test runs. A second `omit` naming five ids dropped **9 items** (the four paged listings plus the omit confirmation itself): 26,381 → **12,180**, `freed 14,201`.
- Ended at **13,623 of 120,064 (11%)** after the verification calls of the turn.

Observations:

- **The running-request rule is absolute.** The current turn's own `omit` and `size` results cannot be edited, so cleanup can never be total: every prune call re-adds itself. The model states this rather than pretending the context is empty.
- **Read-only items survive every prune.** The system entry (6,384 tokens) is listed as read-only and is not an edit target, so it is the floor under the projection — a fixed cost no amount of pruning removes.
- **`search` is the retrieval route for what was dropped**, and its scope is editable kinds only (`44cad9c5a`): a compaction summary or a bash execution is listed but not searchable.

What this does not add to §1: it is again forced pruning, and the `freed` figures are the projection estimator's own numbers, subject to the same drift.

## 4. Not measured yet: the call/return half (2026-12-16, `me/context-call-return-tool`)

The `delegate` extension (17 commits, [context-call-return-timeline.md](context-call-return-timeline.md)) ships with the instrument but no numbers recorded in this repo. What it costs to delegate a task is exactly the quantity this repo exists to measure, and it is measurable with what the extension already exposes:

| To measure | Instrument already there |
|---|---|
| Tokens in vs answer out, per delegation | footer tally `delegations n · ↑… ↓…` (and `· Nk cache` once the provider reports cache reads) |
| How much of a child's prompt a local provider serves from cache | the same tally's cache figure, against a `llama.cpp` server log as in §2 |
| Parent window growth with and without delegating | `context size` before/after a delegation, and again after pruning the parent with `omit` |
| Nested delegation cost | a child installed with `pi install` so it can delegate too — the tally already sums every depth |
| Whether an answer re-entering the parent should be pruned at once | `size` after the tool result lands, then `omit` on the result |

The known leak, stated by the extension's own README and worth measuring rather than assuming: **the returned text is uncapped** — `expectation` steers what comes back, not how much of it, so a child asked for two sentences can re-inflate the parent window the delegation was meant to avoid.

## Takeaway: the model handles its own memory

The pieces together are a paradigm shift in small scope: the model can see how much context is available (`size`, the total line, the nudge), evict what it judges dead (`omit`, `replace`), retrieve from material it dropped (`search`, including omitted entries), and undo (`restore`) — with the history itself untouched and every edit reversible. No new memory system, no side storage: the session file *is* the memory, and the model gets read/write access to its own projection of it.

The bootstrap is the clean demonstration: this tool was built **with the tool in the loop**. The branch `me/context-projection-tool` was developed in one long session that fed 533k input tokens through a 120k window; once the tool shipped, the same model used it to prune that session down to 15% — listing, omitting, replacing, and restoring its own working memory while extending it. A small PoC — 348 lines for the original three actions (`tool.ts` 199 + `items.ts` 149); the six-action surface came with the later commits in the timeline — one flat schema, surprisingly efficient, and it runs on the least likely platform: an Apple M4 with a 120k local context, building its own harness at ~230 tokens/s prefill.

What this does *not* yet show: organic pruning (the model choosing what is dead, unforced), sessions reused across runs, and multi-session memory. Those are the next tests, and the storage already supports all three.

## Reproducing

- Section 1: any pi session with `+context`; watch the nudge and `freed` numbers across a few omit/replace calls; compare `size` before and after.
- Section 3: the same as section 1 on the branch after the cap raise — prune a working session and watch one `omit` call carry the whole batch, then note which items cannot be pruned (the running request, the read-only system entry).
- Section 4 (not yet run): `pi -e examples/extensions/delegate/index.ts` on the `me/context-call-return-tool` branch, delegate one self-contained task, and read the two footer statuses (`delegate: … (L1)` and `delegations n · ↑… ↓…`) against `context size` before and after. Install the example (`cp -r examples/extensions/delegate .pi/extensions/`) first if the child is meant to delegate further.
- Section 2: run pi against llama.cpp (`--provider llama.cpp`, server on the default port), let a session grow past a few requests, then `omit` a mid-history region and read the server log: look for `select ... LCP similarity`, the `prompt processing` progress lines, and `prompt eval time` on the next request. Cache eviction warnings (`making room for prompt cache entry`) appear when several cached prefixes compete for slot memory.