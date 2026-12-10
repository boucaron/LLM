# Context tool testing notes

Companion to [context-primitives-vs-pi.md](context-primitives-vs-pi.md) and [context-tool-timeline.md](context-tool-timeline.md). Two test areas: a live session pruned with the `context` tool itself, and a llama.cpp backend where the pruning's cost is visible in the server log.

## 1. Live session pruning (2026-12-09, `me/context-projection-tool`, pi itself driving the tool)

Deliberately aggressive stress test, not organic usage: a development session was pushed to remove content it judged unneeded, then pushed further — "omit all the tool calls" — to watch how the tool behaves under maximal pruning pressure. Session of ~200 items pruned end-to-end with `list`/`size`/`omit`/`replace`:

- Started at **85,037 of 120,064 tokens (71%)**, with the prune nudge firing at 80% of the compaction threshold.
- Progressive `omit` on finished work (12 → 15 → 48 → 73 targets across calls, group expansion adding the issuing assistant entries each time): 85k → 68.7k → 65.8k → 26.4k → 17.3k.
- `replace` on the biggest remaining prose (four entries, 1,957/1,601/1,121/953 tokens): freed **10,021**, projection 20,364 → 13,036.
- Final `size`: **18,057 of 120,064 (15%)**, no nudge. Everything visible was user messages and prose conclusions; all tool traffic omitted but restorable by id, text still findable via `search`.

Observations worth keeping:

- **The nudge tracks the real count down.** It fires from `getContextUsage()` (provider-corrected), so it disappears as soon as edits bring the provider-side count below the threshold — verified live, twice.
- **Estimator drift is real but not systematic.** One replace reported `freed 10,434` for a 989-token entry (the projection estimator's "before" number); later replaces in the same session reported freed amounts matching the entry's actual size (1,034 and 902 vs 1,121 and 953). Treat single-edit "freed" numbers as approximate; the authoritative count is the next `size` call.
- **`list` bounding works under load.** A 262-item session lists with `size: 50` in bounded output; the uncapped version would have dumped every line. `size` (one line, ~10 tokens) is the cheap probe between edits.
- **Cost of the tool itself**: the big `list` calls in this session were themselves 1,600–5,000 tokens — the largest single items in the session. Budget one list per edit batch, not per edit.

## 2. llama.cpp backend: omitting mid-context forces a re-prefill (Mac M4, Qwen4-35B-A3B-ISTA-IQ3_XXS, 120k window)

Server log excerpt from a session running pi with the context tool on a llama.cpp server (single slot, timestamps in the `3060–3062` range):

```
task 357158: prompt eval 18,996 ms / 4,501 tokens (236.95 t/s)   <- request finishes, releases slot
select: LCP similarity f_sim_best = 0.429, f_keep = 0.230         <- next request picks the slot
alloc: making room for prompt cache entry, removing oldest (1,534 MiB)
task 357630: prompt processing ... 18,558 tokens in 80.57 s (230.33 t/s)
             prompt eval 83,035 ms / 18,562 tokens                 <- full re-prefill
             eval 145 tokens (25.20 t/s)
task 357788: f_sim_best = 0.640, f_keep = 0.469
             prompt eval 63,497 ms / 12,112 tokens (190.75 t/s)    <- another large re-prefill
```

**What it shows.** llama.cpp keeps per-slot prompt caches and selects a slot by LCP (longest common prefix) similarity. An `omit` or `replace` in the *middle* of the history breaks the prefix at the edit point: everything before the edit is still reusable, everything after must be re-prefilled. The second request re-evaluated 18,562 tokens (~83 s at ~230 t/s on M4); the third re-evaluated 12,112 (~63 s). `graphs reused` climbs and `graph reallocs` stay 0 — the compute graph is fine; the KV state is what was lost.

**Cost model, measured.** On this hardware, re-prefill runs at roughly **190–235 tokens/second**. So:

- Omitting a mid-context region costs one prefill of everything after it: ~18k tokens ≈ 80 s once, against the freed tokens' value on every subsequent request.
- Edits near the *end* of the history (the common case — pruning this session's own recent turns) invalidate little: the `f_keep` values (0.23, 0.47) show how much prefix survived.
- Compaction costs the same kind of re-prefill (the summarized history is a new prefix), but fires rarely. Progressive eviction is many small invalidations; the trade is real and the log makes it concrete.

**Correction to the companion document.** §"unaddressed" claimed "on local models there is no cache to break". Wrong as stated: llama.cpp has a slot prompt cache, and this log shows it being broken. The correct statement: hosted providers cache differently (prefix caches billed per read/write), but a local llama.cpp server also caches — the invalidation cost applies locally too, at prefill speed rather than at cache-write pricing.

**Sessions longer than the window.** The same session's pi footer reads:

```
↑533k ↓64k R6.0M CH99.9% 24.9%/120k (auto)
```

(footer.ts: cumulative input tokens ↑, output ↓, cache reads R, cache-hit rate CH, then current context usage vs window.) The session has fed **533k input tokens** through a **120k window** — over 4× the window — while the live context sits at **24.9%**, because projections omit the dead middle. With 99.9% cache-hit reads, the repeated prefix is reused instead of re-paid. Eviction is what makes "session longer than context" a non-problem: the window bounds one request, not the session.

## Takeaway: the model handles its own memory

The pieces together are a paradigm shift in small scope: the model can see how much context is available (`size`, the total line, the nudge), evict what it judges dead (`omit`, `replace`), retrieve from material it dropped (`search`, including omitted entries), and undo (`restore`) — with the history itself untouched and every edit reversible. No new memory system, no side storage: the session file *is* the memory, and the model gets read/write access to its own projection of it.

The bootstrap is the clean demonstration: this tool was built **with the tool in the loop**. The branch `me/context-projection-tool` was developed in one long session that fed 533k input tokens through a 120k window; once the tool shipped, the same model used it to prune that session down to 15% — listing, omitting, replacing, and restoring its own working memory while extending it. A small PoC (348 lines shipped, six actions, one flat schema), surprisingly efficient, and it runs on the least likely platform: an Apple M4 with a 120k local context, building its own harness at ~230 tokens/s prefill.

What this does *not* yet show: organic pruning (the model choosing what is dead, unforced), sessions reused across runs, and multi-session memory. Those are the next tests, and the storage already supports all three.

## Reproducing

- Section 1: any pi session with `+context`; watch the nudge and `freed` numbers across a few omit/replace calls; compare `size` before and after.
- Section 2: run pi against llama.cpp (`--provider llama.cpp`, server on the default port), let a session grow past a few requests, then `omit` a mid-history region and read the server log: look for `select ... LCP similarity`, the `prompt processing` progress lines, and `prompt eval time` on the next request. Cache eviction warnings (`making room for prompt cache entry`) appear when several cached prefixes compete for slot memory.