# Architecture

## The shape: a diamond, not a chain

```
                     ┌───────────────┐
                     │  Shadowbroker │  primary agent — talks to you
                     └───────┬───────┘
                 ┌───────────┼───────────┐
                 ▼           ▼           ▼
            ┌────────┐ ┌─────────┐ ┌─────────┐
            │ Weaver │ │ Stalker │ │ Phantom │  subagents
            └────────┘ └─────────┘ └─────────┘
             planner     external     executor
                         researcher
```

Shadowbroker delegates to all three directly (fan-out), and Weaver/Stalker
report their findings back to Shadowbroker (fan-in) before it hands a
finalized plan to Phantom. None of the three subagents call each other or
delegate further.

## Why this shape specifically

OpenCode limits subagent nesting via `subagent_depth` (default `1`): a
primary agent can invoke a subagent, but that subagent cannot invoke another
subagent unless you raise the limit.

A naive linear chain — Orchestrator → Planner → Executor, where the planner
itself delegates onward to the executor — needs `subagent_depth: 2`. More
hops also means more places for a detailed instruction to get lost in
translation (the "telephone game" problem), and it's harder to reason about
who's allowed to talk to whom.

The diamond avoids both problems:

- Every delegation is exactly one hop deep (default config, no changes
  needed).
- Shadowbroker is the one constant across the whole task — it plans the
  routing, and it's also the natural checkpoint: it sees Weaver's plan (and
  Stalker's research) *before* deciding to commit to execution, without
  needing a dedicated fourth "reviewer" agent.
- Each subagent gets a tightly scoped job and tightly scoped tools/model,
  instead of one agent juggling multiple concerns (routing *and* deep
  planning *and* research *and* execution) in a single prompt.

## The roles

| Agent | Mode | Can edit files? | Can run shell? | Can delegate? |
|---|---|---|---|---|
| **Shadowbroker** | primary | no | no | → weaver, phantom, stalker only |
| **Weaver** | subagent | no | no | no |
| **Stalker** | subagent | no (project) | scoped (`git clone/log/show/diff/checkout` only) | no |
| **Phantom** | subagent | yes | yes | no |

This is enforced with OpenCode's `permission.task` glob-pattern config (not
just written in the prompt) — Shadowbroker's `task` permission explicitly
allows only `weaver`, `phantom`, and `stalker`, and all three subagents have
`task: {"*": "deny"}`, so even if a model tries to get clever and invoke a
different built-in agent (`build`, `general`, etc.) or delegate further, the
tool call is rejected before it happens.

## Why Stalker is a clone, not a reuse of the built-in `scout`

OpenCode ships a built-in `scout` subagent that does similar
dependency/docs research. We didn't touch it or reuse it directly — Stalker
is defined fresh so:

- It's fully visible/editable in this repo (not hidden behind OpenCode's
  built-in agent defaults).
- It can carry MCP tools (`context7`, `gh_grep`) scoped specifically to it,
  without touching the built-in `scout`'s configuration or any other
  project's global config that might rely on default `scout` behavior.
- Its cache convention (`.opencode/.cache/stalker/<repo>/`, project-local)
  is explicit and documented here, rather than relying on undocumented
  internal behavior.

## Why context7/gh_grep live only on Stalker

- **Shadowbroker** just routes — it doesn't need to know current library
  APIs.
- **Phantom** executes an already-researched, already-detailed plan — if it
  needs to look things up mid-execution, that's a sign the plan (Weaver's
  job) wasn't detailed enough yet.
- **Weaver** needs to *know things are true* to write an accurate plan, but
  research is a distinct skill from decomposition — splitting it into
  Stalker keeps Weaver's tool surface (and prompt) focused purely on
  planning, and keeps research reusable/callable independently of any
  specific plan being written.

## What's intentionally not here yet

- **Skills** (`go-dev`, `react-dev`, `db-architect`, `docker-ops`) — parked
  by design. The plan was to express stack-specific conventions as
  `SKILL.md` playbooks loaded on-demand by Phantom (and Weaver, so plans
  already reflect real conventions), rather than spinning up four more
  specialist agents. Not yet written — see the README roadmap.
- **Model tiering** — no agent currently overrides `model`. Subagents
  inherit whichever model invoked them. Worth revisiting once you know
  which providers/models you're running day to day (e.g. a stronger model
  on Weaver, a fast one on Phantom).
