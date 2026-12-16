---
theme: default
title: Beyond the Context Window
info: Decoupling session size from context size in AI coding agents
class: text-center
---

# Beyond the Context Window

### Decoupling Session Size from Context Size

**Model Dynamic Context Control**

Julien BOUCARON · 16 December 2026

---

# The basics

## Three concepts

- **LLM** — The brain. It reads, reasons and makes decisions.
- **Harness** — The environment. It provides tools and manages interactions.
- **Context** — The information the LLM can currently see and use.

And one more:

- **Session** — The accumulated history of the agent's work.

---

# The fundamental constraint

## Sessions grow. Context windows don't.

During a coding task, an agent accumulates:

- Instructions and conversation history
- Files and code
- Decisions and investigation results
- Tool calls and intermediate findings

Eventually, the context reaches its limit.

---

# The traditional assumption

## Everything must fit inside the context.

When the context gets full, we have to:

- Compress the history.
- Start a new session.
- Transfer knowledge elsewhere.
- Repeat investigations when information is missing.

**The context window becomes a constraint on the entire session.**

---

# What if that assumption is wrong?

---

# The paradigm shift

## The session can be larger than the context.

**Session** = Everything accumulated during the work.

**Context** = What the model currently sees.

These are two different things.

---

# A different mental model

## Context is a projection of the session.

The session retains the accumulated information.

The context exposes a selected subset to the LLM.

- The session can grow.
- The context remains bounded.
- Information can be hidden without being deleted.
- Information can be searched and restored.

**We don't need to fit everything. We need to expose what matters.**

---

# Context Engineering

## Manage visibility, not just volume.

Context engineering is the discipline of deciding what information the model should see, and when.

- **Selection** — Keep what matters.
- **Filtering** — Exclude duplicates and outdated information.
- **Progressive disclosure** — Reveal details only when needed.
- **Compression** — Replace details with useful summaries.
- **Isolation** — Keep independent work outside the parent context.
- **Restoration** — Recover information when relevant.

---

# Approach 1: Compaction

## Compress the past.

When context reaches a threshold:

1. Summarize the previous history.
2. Replace the old context with the summary.
3. Continue working in the same session.

**The past is compressed to make room for the future.**

---

# Compaction: Benefits and trade-offs

## Make room, but lose detail.

**Benefits**
- Work continues in the same session.
- Important decisions can survive.
- No explicit task handoff is required.

**Trade-offs**
- Details can be lost during summarization.
- Investigations may need repeating.
- Previous prompt cache reuse can be disrupted.

---

# Approach 2: Task handoff

## Transfer the work.

When context becomes too large:

1. Write progress and decisions into a ledger.
2. Start a fresh session.
3. Load the ledger.
4. Continue the task.

**The knowledge is transferred to a new session.**

---

# Task handoff: Benefits and trade-offs

## Start fresh, but rebuild context.

**Benefits**
- Clean context.
- Explicit task boundaries.
- Progress survives between sessions.
- Previous work can be documented.

**Trade-offs**
- Previous session context is no longer active.
- Missing details may need reloading.
- Cache reuse across sessions is not preserved.

---

# A different approach

## Keep the session. Change what the model sees.

Instead of replacing history or starting a new session:

**Let the LLM manage its own working context.**

This is the idea behind:

# Model Dynamic Context Control

---

# Model Dynamic Context Control

## Four fundamental operations

- **Omit** — Exclude information from the active context.
- **Search** — Find information anywhere in the session.
- **Restore** — Bring previously hidden information back.
- **Rewrite** — Replace outdated or less useful information.

The model dynamically manages its own working set.

---

# The key distinction

## Hiding is not deleting.

Traditional approaches often compress or transfer knowledge to make room.

Dynamic Context Control separates:

- **Retention** — What the session remembers.
- **Visibility** — What the model currently sees.

**Information can leave the context without leaving the session.**

---

# How it works

## Context as a projection

The session is the source of truth.

The context is built from the session according to the current visibility of its entries.

- Session: retains conversation history.
- Context: exposes selected entries.
- Projection: determines what reaches the LLM.

**The session doesn't have to fit inside the context window.**

---

# Implementation: Pi

## Extend the agent harness.

I extended Pi with context-management tools.

The LLM can manipulate session entries through ordinary tool calls.

- **List** — Inspect context entries.
- **Omit** — Exclude entries from the active context.
- **Restore** — Bring omitted entries back.
- **Replace** — Rewrite entries.
- **Search** — Find information, including omitted entries.

---

# The execution flow

## Context management happens through tools.

Session history

↓

Context edits

↓

Context projection

↓

LLM

The model decides what to keep visible as the task evolves.

---

# What changes?

## Context limits no longer define session boundaries.

- **Long-running sessions** — Continue beyond context capacity.
- **Reversible eviction** — Hide without permanently discarding.
- **On-demand retrieval** — Recover findings instead of repeating work.
- **Adaptive context** — Adjust the working set as the task evolves.
- **Knowledge continuity** — Preserve accumulated information.

The context remains bounded. The session doesn't have to.

---

# The trade-offs

## Dynamic control is not free.

- The LLM must make good visibility decisions.
- Hidden information can become relevant later.
- Searching and restoring information have costs.
- Rewriting entries can lose details.
- Context changes can disrupt prompt-cache reuse.

**We exchange destructive context management for dynamic retrieval and control.**

---

# Prompt caching matters

## Context size is not the only optimization.

Dynamic context management must balance:

- Context relevance.
- Token consumption.
- Cache reuse.
- Retrieval cost.
- Information preservation.

A smaller context is not automatically cheaper if it causes repeated cache misses or unnecessary retrieval.

---

# A transversal tool: Subagents

## Delegate work. Get back results.

A parent agent delegates a task to an independent subagent.

Each delegation defines:

- **Objective** — What needs to be done?
- **Expected return** — What should come back?

Subagents work independently and report their findings.

---

# Subagents: Benefits and trade-offs

## Parallel work comes with coordination costs.

**Benefits**
- Split large tasks into smaller ones.
- Reduce the parent's working context.
- Improve focused investigation.
- Execute independent tasks in parallel.

**Trade-offs**
- Delegation and coordination cost.
- Duplicate investigations.
- Conflicting findings.
- Results require integration and validation.

---

# Parallel agents and swarms

## More agents, more coordination.

Parallelism introduces:

- Shared resources.
- Conflicting changes.
- Synchronization issues.
- More results to review.

**More agents do not automatically mean more productivity.**

Orchestration is work too.

---

# Three approaches

## Different relationships between session and context.

| | Compaction | Handoff | Dynamic Control |
|---|---|---|---|
| Session size | Grows | Starts over | Can grow beyond context |
| Session | Same | New | Same |
| Context size | Bounded | Bounded | Bounded |
| Context | Summarized | Rebuilt | Projected |
| Knowledge | Compressed | Transferred | Retained |
| Retrieval | Summary | Ledger | Search / restore |

**Only Dynamic Context Control allows the session to grow independently of the context window.**

Subagents complement all three approaches.

---

# From theory to practice

## Context Engineering in action

**GitHub:**

[github.com/boucaron/llm-system-lab](https://github.com/boucaron/llm-system-lab)

A practical exploration of:

- Context as a working set.
- Reversible eviction.
- Search and restoration.
- Context projection.
- Task isolation.
- Cache and cost measurements.

---

# Experiment 1: Proof of concept

## 533K tokens in the session.

**120K tokens in the active context.**

Approximately 22.5% of the session size exposed to the model.

Information was not simply deleted.

It could be searched and restored.

---

# Experiment 2: Multiple days

## A 3.7M-token session.

**120K-token active context.**

A session-to-context ratio of approximately **30.8×**.

The session continued to accumulate information without requiring all of it to fit into the context.

---

# What does this demonstrate?

## Session size and context size are independent dimensions.

The context window remains finite.

But the accumulated session can grow far beyond it.

The agent can selectively access its history instead of carrying the entire history in every prompt.

---

# Rethinking context limits

## The fundamental paradigm shift.

Compaction compresses the past.

Handoff transfers the work.

Dynamic Context Control manages visibility.

Subagents distribute the work.

But the fundamental change is:

**We no longer need to fit everything the agent knows into what the model can currently see.**

---

# Beyond the Context Window

## The context is a working set.

## The session is the accumulated knowledge.

**The goal is not to remember everything at once.**

**The goal is to make the right information available when needed.**

---

# Links

- [Model Dynamic Context Control — Pi implementation](https://github.com/boucaron/pi/tree/me/context-call-return-tool)
- [LLM System Lab — Experiments](https://github.com/boucaron/llm-system-lab)