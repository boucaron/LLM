# The context tool timeline: what was built after the paper-vs-pi comparison

> **Summary.** The commit-by-commit record of what was built on pi's `me/context-projection-tool` branch after the paper-vs-pi comparison: projection layer → the `context` tool (`list`/`omit`/`replace`) → total line + prune nudge + `search` → `size` → `restore` → bounded `list` → main merge, then two post-tag commits (target caps, further main merge). It closes every open item from the companion document except `push`/`call`, which remain deferred. Final surface: six actions, one flat schema.

*Jargon used across the five context documents is defined in [context-glossary.md](context-glossary.md).*

Companion to [context-primitives-vs-pi.md](context-primitives-vs-pi.md); testing notes: [context-tool-testing-notes.md](context-tool-testing-notes.md). That document walked the paper's plan against pi and ended with a build list (total token line, prune rule, search), deferred items (`push`, `call`), and open questions (which fraction fires the prune rule, search bounds, whether `restore` is needed). This document records what was then actually built on `me/context-projection-tool`, in commit order, and how each commit maps to that build list. The table now extends past the tag with two post-tag commits (2026-12-12): target caps and a further main merge.

Repo: [boucaron/pi](https://github.com/boucaron/pi) (fork of earendil-works/pi), branch [`me/context-projection-tool`](https://github.com/boucaron/pi/tree/me/context-projection-tool), pinned by tag `context-projection-tool-2026-12` (commit `c33becf9d`), all commits by Julien BOUCARON. `git show <id>` for any diff; the merge `c33becf9d` needs `git show c33becf9d -m`.

## Timeline

| Commit | Date | What it did | Size | Maps to |
|---|---|---|---|---|
| `466db0fec` | 2026-09-21 | Projection layer on main: `buildSessionProjection()`, `projectContextEntry()`, `ContextEditEntry`, `pi.appendContextEdit()`. Pre-existing before the tool; already covered in the companion doc (§A, §B). | 3,632+ | Foundations |
| `066bb67cc` | 2026-12-06 | The `context` tool itself: `list` / `omit` / `replace`, ids as the interface, the three validity rules, `MAX_TARGETS_PER_CALL = 20`, flat schema for llama.cpp grammars, model-only exposure, off by default. | 17 files, +1,016 | §B in companion ("built, differently") |
| `8efabd28c` | 2026-12-08 | Total token line on `list` from `getContextUsage()`; prune nudge keyed to the compaction threshold (`shouldCompact()`-derived fraction of window-minus-reserve, default 0.75); `search` action over the active branch, including omitted material. | 18 files, +497 | §G items 1–2 and §H — all three "worth building" rows except search bounds refinement |
| `26f0df991` | 2026-12-08 | `size` action: the size lines alone, no items — a one-line probe that costs almost nothing. | 3 files, +94 | Cost-of-`list` problem (companion, "unaddressed") |
| `2de0ac555` | 2026-12-09 | `restore` action; tagged-union edit entries (kind tag instead of `in` checks); session format v4. | 23 files, +440 | Companion Q6 — `restore` was built |
| `566cbb326` | 2026-12-09 | `list` takes a required `size` (max items, oldest first, truncation notice) and `includeOmitted` (default false; omitted items hidden with a note). | 5 files, +122 | Cost-of-`list`, bounded: a long session no longer dumps every line |
| `c33becf9d` | 2026-12-09 | Merged main into the branch; one conflict (CHANGELOG), resolved. Tests green after the merge (regenerated gitignored model data), full build clean. | merge | — |
| `1d7ed1b17` | 2026-12-12 | Post-tag caps: `omit` at 128 targets (raised from 20), `restore` at 32, `list` at 32 items; CHANGELOG and `docs/cli.md` updated, tests extended. | 4 files, +68/−14 | — (post-tag) |
| `b50b01cd1` | 2026-12-12 | Post-tag: merged main into the branch again (repo-wide: CI workflows, p2 app, etc.). Fork branch now at this commit; the tag still pins `c33becf9d`. | merge | — (post-tag) |

## Where this leaves the companion doc

- **"Not covered, worth building": all three done.** Total line and prune rule shipped in `8efabd28c`; search shipped in the same commit. Both §G sub-questions are closed in the code: the fraction fires at **0.75** of the compaction threshold by default (`contextPruning.fraction`, `settings-defaults.ts`; configurable, with a fixed-token budget as the alternative rule), and the nudge **does carry the size output** — it rides on `list` from `8efabd28c` and on the `size` action from `26f0df991` (`pruneNudge` inside `sizeLines`), so no extra round trip. (An earlier note here said the nudge was a standalone line; wrong — verified in `8efabd28c` and `c33becf9d`: `listResult` prepends `sizeLines`, which includes the nudge.)
- **Q6 (`restore`): resolved by building it** (`2de0ac555`). Live use in this session: un-omitting is a same-id edit, and the tool exposes it.
- **Open question 2 (search bounds): partially decided in practice.** Search runs over the active branch with capped output; exact caps live in the code (`8efabd28c`).
- **Cost-of-`list` (the companion's open point): addressed twice.** `size` gives a cheap total-only probe; `566cbb326` bounds `list` itself with a required item count.
- **Deferred items unchanged:** `push` and `call` remain unbuilt, as the companion recommends. Nothing in these commits moves toward them.
- **Unchanged from the companion:** the paper-vs-pi verdicts (drop `mark`/`deleteMarked`, drop map/reduce, no checkpointing) stand; these commits added nothing to those lists.

## State

Branch `me/context-projection-tool` is merged with main (`c33becf9d`), tests and build green, pushed to the fork and pinned by tag `context-projection-tool-2026-12`. The fork branch is at `b50b01cd1` (the two post-tag rows above); the tag `context-projection-tool-2026-12` still pins `c33becf9d`. Tool surface after all commits: `list` (required `size`, optional `includeOmitted`), `size`, `omit`, `replace`, `restore`, `search` — six actions, one flat schema.

This file lives in the LLM experiments repo (`/Users/boucaron/dev/LLM/`). Nothing here is staged or committed yet.