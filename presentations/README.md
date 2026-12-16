# Presentations

Slide decks for the talk **Beyond the Context Window — Decoupling session size from context size: Model Dynamic Context Control** (Julien Boucaron, 16 December 2026).

The spoken counterpart of the [context engineering](../context-engineering-practical-experiments.md) thread of the repo: a coding session accumulates more knowledge than any context window can hold, so the agent itself — not just the harness — should decide what stays in its active working context.

## Files

| File | Description |
| --- | --- |
| `beyond_the_context_window_V1.md` | The current version of the slides (Slidev Markdown) |
| `beyond_the_context_window_V1.pdf` | Slidev PDF export of V1 |
| `beyond-the-context-window-V0.md` | The earlier draft |
| `beyond-the-context-window-V0.pdf` | Slidev PDF export of V0 |

## Working with the slides

Each `.md` file is a Slidev deck: one slide per `---` separator. The `.pdf` files are exports, not sources — regenerate them from the Markdown when the slides change, e.g.:

```bash
npx slidev export --format pdf beyond_the_context_window_V1.md
```

Keep the Markdown and the PDF in sync in the same commit.
