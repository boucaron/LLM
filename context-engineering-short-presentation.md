
---
theme: default
title: Context Engineering for AI Coding Agents
info: Managing context, knowledge and work in agentic systems
class: text-center
---

# Context Engineering for AI Coding Agents

### Beyond the context window with *Model Dynamic Context Control*
###
### Julien BOUCARON 16th December 2026

---

# The basics

- **LLM** — The brain. It reads, reasons and makes decisions.
- **Harness** — The environment. It provides tools, instructions and manages interactions.
- **Context** — The information the LLM can currently see and use.
- **Cache** — Reuses previously processed input to save time and cost.

The LLM does the thinking. The harness manages the environment.

---

# The problem

## Context keeps growing. Its size is limited.

During a coding task, the agent accumulates:

- Instructions and conversation history
- Files and code
- Decisions and investigation results
- Intermediate work and temporary findings

Eventually, the context reaches its limit.

**How do we make room without losing knowledge, wasting cache or repeating work?**

---

# Context Engineering

## Context is a working set, not a history.

The goal isn't to keep everything in front of the model.

The goal is to provide the right information, at the right time.

Context engineering includes:

- **Selection** — Keep what matters.
- **Filtering** — Remove duplicates and outdated information.
- **Progressive disclosure** — Reveal details only when needed.
- **Compression** — Change information into a more useful form.
- **Isolation** — Keep independent work out of the parent context.
- **Restoration** — Bring back information when needed.

**Think about context as something to manage, not just something that fills up.**

---

# Approach 1: Compaction

## Summarize the past to make room.

When context reaches a threshold, the harness triggers a summary and replaces the old history.

**Advantages**
- Work can continue longer.
- Important decisions can survive.

**Issues**
- Details can be lost.
- Files and investigations may need repeating.
- Previous prompt cache is evicted.

---

# Approach 2: Task handoff

## Pass knowledge to a fresh session.

The agent writes progress and decisions into a separate ledger. A new session reads it and continues.

**Advantages**
- Clean context.
- Clear task boundaries.
- Progress survives between sessions.

**Issues**
- Previous session cache is lost.
- Missing details can cause repeated work.
- Files and data may need to be read again.

---

# My contribution: Model Dynamic Context Control

## Let the LLM manage its working context.

The harness provides context-management tools.

The LLM can:

- **Hide** — Exclude information from the active context.
- **Search** — Find information in the session.
- **Restore** — Bring omitted information back.
- **Rewrite** — Replace outdated or less useful information.

**The session stores what happened. The projection determines what the model sees.**

---

# My contribution: Benefits and trade-offs

## Flexible context, without starting over.

**Advantages**

- Keep the same session.
- Preserve knowledge without exposing everything.
- Retrieve previous information instead of repeating investigations.
- Control context size dynamically.

**Issues**

- The LLM must make good decisions.
- Hidden information can become relevant.
- Context changes can break prompt-cache reuse.
- Searching and restoring information also have a cost.

---

# Implementation: Context as a projection

## The session is the source of truth.

Pi maintains a session containing the conversation history.

Context is a projection of that session: it determines which entries are exposed to the LLM.

The implementation separates two things:

- **Session** — Retains the conversation and its entries.
- **Context** — Defines the information currently visible to the model.

**Omitting information doesn't mean deleting knowledge.**

---

# Implementation: Context management tools

## The LLM manipulates its own context.

I extended Pi with tools that allow the LLM to manipulate session entries.

- **List** — Inspect context entries.
- **Omit** — Exclude entries from the active context.
- **Restore** — Bring omitted entries back.
- **Replace** — Rewrite entries with more useful information.
- **Search** — Find information, including omitted entries.

### The flow

Session history → Context edits → Context projection → LLM

**Context management happens through ordinary tool calls.**

[Implementation: Pi context management](https://github.com/boucaron/pi/tree/me/context-call-return-tool) [https://github.com/boucaron/pi/tree/me/context-call-return-tool](https://github.com/boucaron/pi/tree/me/context-call-return-tool)

---

# A transversal tool: Subagents

## Delegate work, get back results.

A parent agent delegates a task to an independent subagent.

Each delegation defines:

- **Objective:** What needs to be done?
- **Expected return:** What should come back?

Subagents work independently and report their findings to the parent.

**The parent delegates the work, the subagent handles the task.**

---

# Subagents: Benefits and trade-offs

## Parallel work comes with coordination costs.

**Advantages**

- Split larger tasks into smaller ones.
- Reduce the parent's working context.
- Improve quality through focused investigation.
- Execute independent tasks in parallel.

**Issues**

- Delegation and coordination have a cost.
- Agents may duplicate work.
- Results can conflict or become inconsistent.
- Findings must be integrated and validated.

**Delegation saves context, but orchestration requires work.**

---

# Parallel agents & swarms

## More agents, more coordination.

Multiple agents can work simultaneously.

But parallelism introduces:

- Duplicated investigations and work.
- Shared resources and conflicting changes.
- Synchronization and dependency issues.
- More results to review and integrate.

**Orchestration is key, but orchestration is work too.**

More agents do not automatically mean more productivity.

---

# Three approaches. One challenge.

| | Compaction | Handoff | Model Dynamic Control |
|---|---|---|---|
| Context | Summarized | Rebuilt | Managed |
| Session | Same | New | Same |
| Cache | Evicted | New cache | Evicted potentially |
| Knowledge | Compressed | Transferred | Retained |

**Subagents complement all three approaches.**

They distribute the work, but introduce coordination costs.

---

# From theory to practice

## Context Engineering in action

[github.com/boucaron/llm-system-lab](https://github.com/boucaron/llm-system-lab)

A practical exploration of context engineering for agents.

- Context as a working set.
- Reversible eviction, search and restoration.
- Context projection instead of destructive history editing.
- Task isolation and result passing.
- Real-world experiments and cache-cost measurements.

### A working experiment

#### Small poc test
 A 533K-token session was reduced to 15% of its original size, with a 120K-token context.
#### Multiple days test
 A 3.7M-token session running with a 120K-token context.

The information wasn't simply deleted: it could be searched and restored.

---

# The key idea

## Don't throw knowledge away just to make room.

Compaction summarizes it.

Handoff transfers it.

Dynamic context control manages access to it.

Subagents distribute the work.

**The goal: preserve knowledge, reduce repeated work and spend coordination effort where it creates value.**

