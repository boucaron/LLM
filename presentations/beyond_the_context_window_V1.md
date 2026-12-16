---

# Beyond the Context Window

## Decoupling session size from context size

**Model Dynamic Context Control**

## Julien BOUCARON · 16 December 2026

---

# What if an agent could work for days without forgetting?

A complex coding task creates more information than a model can keep in its active context.

- Requirements and instructions
- Code exploration and investigation
- Tool calls and intermediate results
- Decisions, experiments and corrections

---

## **Why should the context window define how long an agent can work?**

# A coding session keeps accumulating knowledge

**What the agent does**

- Reads files and explores code
- Runs commands and tests
- Investigates failures
- Makes and revises decisions

**What accumulates**

- Conversation history
- Tool inputs and outputs
- Findings and hypotheses
- Implementation details

---

## The session grows as the work progresses.

# Four concepts to distinguish

**LLM**

The model: reads, reasons and makes decisions.

**Harness**

The environment: provides tools and manages interactions.

**Context**

The information the LLM can currently see and use.

**Session**

The accumulated history of the agent's work.

The distinction between the last two is the foundation of this presentation.

---

# The fundamental constraint

## Sessions grow. Context windows don't.

During a coding task, the active context eventually approaches its limit.

**Accumulated session**

Growing

≠

**Active context**

Bounded

**The context window becomes a constraint on the entire session when we assume everything must remain visible.**

---

# The traditional assumption

## Everything must fit inside the context.

When the context gets full, common strategies include:

- Compaction — compress the previous history.
- **Task handoff** — transfer progress to a new session.
- **External notes** — store selected knowledge elsewhere.
- **Repeated investigation** — recover details that did not survive.

These strategies help, but they treat context pressure as a problem that must be solved by compressing, transferring or rebuilding the working state.

---

# What if that assumption is wrong?

**The session can be larger than the context.**

Accumulated information does not all need to be visible at once.

---

# What is a session?

## The accumulated history of an agent's work

**SESSION**

What has accumulated over time:

- Instructions
- Code and files
- Investigations
- Decisions
- Tool history
- Findings

**The session grows as the agent works.**

---

# What is context?

## The information the model can currently see

**ACTIVE CONTEXT**

What the model needs to work now:

- Current instructions
- Relevant decisions
- Current findings
- Information needed next

**The active context must remain bounded.**

## Context is a projection of the session.

---

# Context is a projection of the session

```mermaid {scale: 0.65}
flowchart TB
    S["SESSION Accumulated information"] --> P["CONTEXT PROJECTION Select what is visible"]
    P --> C["ACTIVE CONTEXT Bounded working set"]
    C --> L["LLM Reason and act"]
    L -->|tool calls / new information| S
```

---

# Context is a projection of the session

- The session retains accumulated information.
- The context exposes a selected subset to the LLM.
- Information can be hidden without being deleted.
- Relevant information can be searched and restored.

## **We do not need to fit everything. We need to expose what matters.**

---

# **Context Engineering**

## **Manage visibility, not just volume.**

Context engineering is the discipline of deciding what information the model should see, and when.

- **Selection:** Keep what matters now.
- **Filtering:** Exclude duplicates and outdated information.
- **Progressive disclosure:** Reveal details only when needed.
- **Compression:** Replace detail with useful summaries.
- **Isolation:** Keep independent work outside the parent context.
- **Restoration:** Recover information when relevant.

---

# Approach 1: Compaction

## Compress the past to make room for the future.

```mermaid {scale: 0.7}
flowchart LR
    A["Large active context"] --> B["Summarize history"]
    B --> C["Replace older detail"]
    C --> D["Continue in same session"]
```

**Benefits**

- Work continues in the same session.
- Important decisions can survive.
- No explicit task handoff is required.

**Trade-offs**

- Details can be lost during summarization.
- Investigations may need repeating.
- Prompt-cache reuse can be disrupted.

---

# Approach 2: Task handoff

## Transfer the work to a fresh session.

```mermaid {scale: 0.7}
flowchart LR
    A["Current session"] --> B["Write progress / ledger"]
    B --> C["Start new session"]
    C --> D["Load ledger"]
    D --> E["Continue task"]
```

**Benefits**

- Clean context and explicit task boundaries.
- Progress can survive between sessions.
- Previous work can be documented.

**Trade-offs**

- Previous session context is no longer active.
- Missing details may need reloading.
- Context and cache state must be rebuilt.

---

# Three approaches, three philosophies

| <br>           | Compaction     | Task handoff    | Dynamic Context Control |
| -------------- | -------------- | --------------- | ----------------------- |
| Session        | Same           | New             | Same retained session   |
| Context        | Summarized     | Rebuilt         | Projected               |
| Knowledge      | Compressed     | Transferred     | Retained in session     |
| Retrieval      | Summary        | Ledger / reload | Search / restore        |
| Main operation | Reduce history | Move work       | Manage visibility       |

Dynamic Context Control lets one retained session grow independently of the active context.

---

# A different approach

**Keep the session.**

**Change what the model sees.**

**Let the LLM manage its own working context.**

**Model Dynamic Context Control**

---

# Model Dynamic Context Control

## Four fundamental operations

**Omit**

Exclude entries from the active context.

**Search**

Find information anywhere in the session, including omitted entries.

**Restore**

Bring previously hidden information back into the active context.

**Rewrite**

Replace entries with updated or more useful information.

## The model dynamically manages its own working set.

---

# Hiding is not deleting

## Separate information retention from context visibility.

**RETENTION**

What remains available in the session.

- Accumulated information is preserved.
- Previous investigations remain accessible.
- Omitted entries are not deleted.

**VISIBILITY**

What is currently exposed to the model.

- Only a selected working set is active.
- Irrelevant information can be omitted.
- Relevant information can be restored when needed.

---

# The key principle

## Information can leave the context without leaving the session.

**SESSION**

The complete accumulated history of the agent's work.

**ACTIVE CONTEXT**

A selected subset of that history, exposed to the model.

The session retains the information.

The context determines what the model sees.

## Manage visibility, not retention.

---

# Implementation in Pi

## Extend the agent harness.

I extended Pi with context-management tools.

The LLM can manipulate session entries through ordinary tool calls.

- **size · list** — measure the active context, then inspect its entries: bounded, paged, with ids and read-only markers.
- **omit · replace · restore** — exclude entries, shorten one entry, or bring hidden ones back.
- **search** — find information anywhere in the session, including omitted entries.
- Append-only edits, and a prune nudge at 75% of the compaction threshold.

Call / return: the `delegate` extension — a child session with its own context, returning only its answer.

Implementation: [boucaron/pi — `me/context-call-return-tool`](https://github.com/boucaron/pi/tree/me/context-call-return-tool)

---

# A concrete context-management cycle

## Example: investigating a complex bug

```mermaid {scale: 0.75}
flowchart LR
    A["Explore code<br/>and investigate"] --> B["Accumulate findings<br/>and tool results"]
    B --> C["Omit older entries,<br/>continue with<br/>current working set"]
    C --> D{"Earlier finding<br/>needed?"}
    D -->|Yes| E["Search omitted history,<br/>restore relevant information"]
    E --> C
    D -->|No| C
```

The agent does not need to carry every previous investigation in every model call.

## It needs a way to find and recover relevant information when required.

---

# The execution flow

```mermaid {scale: 0.55}
flowchart TB
    A["Session history: Accumulated entries"] --> B["Context management: Omit · Search · Restore · Rewrite"]
    B --> C["Context projection: Build active working set"]
    C --> D["LLM: Reason and choose next action"]
    D -->|New tool calls and findings| A
```

Context management changes what is exposed to the model.

The session remains the retained history used to construct the next context.

---

# Subagents: Delegate work, get back results

A parent agent can delegate an independent task to a subagent.

Each delegation defines:

- **Objective** — what needs to be done?
- **Expected return** — what should come back?

Subagents work independently and report their findings.

**In Pi:** the `delegate` extension runs the child **inside the parent's process**, gives it only its instruction — never the parent's accumulated transcript — and returns only its final answer: the child's tool calls and intermediate steps never re-enter the parent's context. Recursion is bounded at depth 3.

## **Subagents complement context management; they do not replace it.**

---

# Delegation as implemented in Pi

## The `delegate` extension.

A child session inside the parent's own process — no fork, no child OS process — started from its system prompt plus one instruction, never the parent's transcript, and discarded once its answer comes back.

- `task`, plus an optional `expectation` for the shape of the return.
- Depth bounded at 3 by the harness, not supplied by the model.
- Live activity in a parent widget, nested levels relayed one indent deeper.
- A footer label for the depth, and a tally of what every delegation costs.
- `/child`, `/child-cancel`, `/child-detail`, `/child-log` reach the child afterwards.

The panel and the tally are display state: none of it enters the parent's context. One child at a time, blocking — a single-slot local server never sees two requests.

Also published for stock pi as a standalone package: [boucaron/pi-extension-delegate](https://github.com/boucaron/pi-extension-delegate).

---

# Parallel agents: productivity benefits

**More agents can increase productivity when tasks are independent.**

**Benefits**

- Split large tasks into smaller ones.
- Reduce the parent's working context.
- Improve focused investigation.
- Execute independent tasks in parallel.

**Key takeaway:** Parallelism helps distribute work and accelerate execution.

---

# Parallel agents: coordination costs

**More agents also introduce coordination overhead.**

**Trade-offs**

- Delegation and coordination overhead.
- Duplicate investigations.
- Conflicting findings or changes.
- Results require integration and validation.

**Key takeaway:** Orchestration is work too.

---

# Dynamic Context Control is not free

The approach introduces its own engineering challenges:

- The LLM must make good visibility decisions.
- Hidden information can become relevant later.
- Searching and restoring information have costs.
- Rewriting entries can lose details.
- Context changes can disrupt prompt-cache reuse.

Measured on the local harness: one mid-context omission broke the llama.cpp prompt-cache prefix and forced a re-prefill of everything after it — ~18.5k tokens, ~83 s at ~230 tokens/s on an M4 — paid once, against freed tokens on every later request. And a delegated task returns its answer uncapped: the expected return steers what comes back, not how much of it.

We exchange destructive context management for dynamic retrieval and control.

---

# Prompt caching changes the economics

## Context size is not the only optimization.

Dynamic context management must balance:

- Context relevance
- Token consumption
- Cache reuse
- Retrieval cost
- Information preservation

A smaller context is not automatically cheaper if it causes repeated cache misses or unnecessary retrieval.

**Conceptual total cost**

Input + Retrieval + Cache misses + Management

## A framework for evaluation, not a measured cost equation.

---

# From theory to practice

## Context Engineering in action

**LLM System Lab**

[github.com/boucaron/llm-system-lab](https://github.com/boucaron/llm-system-lab)

A practical exploration of:

- Context as a working set
- Reversible eviction
- Search and restoration
- Context projection
- Task isolation
- Cache and cost measurements

---

# Experiment 1: Proof of concept

**Accumulated session**

533K tokens

**Active context**

120K tokens

**22.5%**

of accumulated session size exposed as active context.

## Information was not simply deleted. It could be searched and restored.

---

# Experiment 2: Multiple days

**Accumulated session**

3.7M tokens

**Active context**

120K tokens

**30.8×**

session-to-active-context ratio.

The session continued to accumulate information without requiring all of it to fit into the active context.

---

# What do these experiments demonstrate?

## Session size and context size are independent dimensions.

Demonstrated in the proof of concept

- Large retained sessions.
- Bounded active context.
- Search and restoration of omitted information.
- Continued knowledge accumulation.

---

# What remains to be measured?

## Architectural feasibility does not establish performance.

**Important areas for further measurement**

- Task quality and correctness.
- Retrieval latency and reliability.
- Token and monetary overhead.
- Prompt-cache performance.
- Comparative performance against compaction and handoff.
- What a delegation costs: the tokens a child spends against the answer that comes back.
- How much of a delegated answer re-inflates the parent's context, and when it should be pruned.

The experiments demonstrate architectural feasibility. They do not, by themselves, establish that the approach is faster, cheaper or more reliable.

---

# Rethinking context limits

| Approach                | Fundamental operation |
| ----------------------- | --------------------- |
| Compaction              | Compress the past     |
| Handoff                 | Transfer the work     |
| Dynamic Context Control | Manage visibility     |
| Subagents               | Distribute the work   |

We no longer need to fit everything the agent knows into what the model can currently see.

---

# Beyond the Context Window

The context is a working set.

The session is accumulated knowledge.

Don't make the model remember everything.

Make everything retrievable.

## Model Dynamic Context Control

---

# Links & implementation

- **Pi implementation:** [github.com/boucaron/pi/tree/me/context-call-return-tool](https://github.com/boucaron/pi/tree/me/context-call-return-tool)
- **Context tool documentation:** in the Pi repository — `packages/coding-agent/docs/psi-context.md`
- **`delegate` for stock pi, as a package:** [github.com/boucaron/pi-extension-delegate](https://github.com/boucaron/pi-extension-delegate)
- **LLM System Lab:** [github.com/boucaron/llm-system-lab](https://github.com/boucaron/llm-system-lab)


## Questions?

---

# Appendix: Questions worth investigating

These are useful directions for future evaluation and discussion:

- How is session size measured, and what exactly is retained?
- What is the retrieval latency for omitted entries?
- How often does the agent fail to restore relevant information?
- What is the impact on task success and code quality?
- How does prompt-cache reuse change?
- Under what workloads does dynamic control outperform compaction?
- What safeguards are needed when rewriting session entries?
- What does a delegation cost, and how deep should delegation be allowed to go?

