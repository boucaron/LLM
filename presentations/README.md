# Presentations

Slide decks for the talk **Beyond the Context Window — Decoupling session size from context size: Model Dynamic Context Control** (Julien Boucaron, 16 December 2026).

The spoken counterpart of the [context engineering](../context-engineering-practical-experiments.md) thread of the repo: a coding session accumulates more knowledge than any context window can hold, so the agent itself — not just the harness — should decide what stays in its active working context.

## Files

| File | Description |
| --- | --- |
| `beyond_the_context_window_V1.md` | The current version of the slides (Slidev Markdown, 37 slides) |
| `beyond_the_context_window_V1.pdf` | Slidev PDF export of V1 |
| `beyond-the-context-window-V0.md` | The earlier draft |
| `beyond-the-context-window-V0.pdf` | Slidev PDF export of V0 |

## Deck status

V1 last updated **16/12/2026**, in step with the shipped implementation on the [`me/context-call-return-tool`](https://github.com/boucaron/pi/tree/me/context-call-return-tool) branch:

- *Implementation in Pi* lists the tool as it ships — `size` · `list` · `omit` · `replace` · `restore` · `search`, append-only edits, the prune nudge at 75% of the compaction threshold — and names the `delegate` call/return extension.
- New *Delegation as implemented in Pi* slide: the in-process child session, its constructed context and discarded transcript, the `task` / `expectation` contract, the depth-3 guard, and the parent-side visibility that never enters the parent's context (activity panel, depth label, delegation tally, `/child` commands). It also states the constraint that matters on a single-slot local server — one child at a time, blocking — and links the standalone package.
- *Dynamic Context Control is not free* now carries the measured cache cost: one mid-context omission broke the llama.cpp prefix cache and forced a ~18.5k-token re-prefill (~83 s at ~230 t/s on an M4) — see [context-tool-testing-notes.md](../context-tool-testing-notes.md) §2.
- *Links & implementation* names both forms of the work: the fork branch for the `context` tool, and [`pi-extension-delegate`](https://github.com/boucaron/pi-extension-delegate) for delegation on stock pi.
- *What remains to be measured?* and the appendix ask for the delegation numbers still missing from this repo ([context-call-return-timeline.md](../context-call-return-timeline.md) closes with them).

V0 is kept as the earlier draft and is not updated.

## Working with the slides

Each `.md` file is a Slidev deck: one slide per `---` separator. The `.pdf` files are exports, not sources — regenerate them from the Markdown when the slides change, in the same commit.

The Slidev CLI is published as `@slidev/cli` (`npx slidev` does not resolve), and the exporter needs a few peer pieces installed next to it. A scratch folder keeps them out of the repo:

```bash
mkdir -p /tmp/slidev-export && cd /tmp/slidev-export
npm init -y
npm i @slidev/cli @slidev/theme-default mermaid playwright-chromium   # mermaid: the deck's diagrams
                                                          # playwright-chromium: @slidev/cli's export peer

node node_modules/@slidev/cli/bin/slidev.mjs \
  "<abs path>/presentations/beyond_the_context_window_V1.md" \
  --format pdf \
  --output "<abs path>/presentations/beyond_the_context_window_V1.pdf" \
  --executable-path "C:/Program Files/Google/Chrome/Application/chrome.exe" \
  --timeout 90000
```

`--executable-path` reuses an installed Chrome instead of downloading Playwright's Chromium (`PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1` at install time).

Before exporting, check that no slide is clipped — Slidev silently overflows a frame, and the PDF looks fine while content is cut. Start the dev server (`node node_modules/@slidev/cli/bin/slidev.mjs <deck> --port 3033`), step through the slides at 1280×720 and compare each `.slidev-layout`'s `scrollHeight` with its `clientHeight`; anything over the frame needs trimming (or a smaller `scale` on its mermaid block). The current V1 was checked this way: all 37 slides fit.
