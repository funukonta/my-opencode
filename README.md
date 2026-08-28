# Shadowbroker Kit

A minimal, purpose-built multi-agent setup for [OpenCode](https://opencode.ai)
— my own small alternative to kitchen-sink kits like `oh-my-opencode` /
`opencode-agent-kit`. Four agents, one clear shape, nothing you don't need.

```
                     ┌───────────────┐
                     │  Shadowbroker │  orchestrator (primary, Tab-selectable)
                     └───────┬───────┘
                 ┌───────────┼───────────┐
                 ▼           ▼           ▼
            ┌────────┐ ┌─────────┐ ┌─────────┐
            │ Weaver │ │ Stalker │ │ Phantom │
            └────────┘ └─────────┘ └─────────┘
             planner    researcher   executor
```

See [`docs/architecture.md`](docs/architecture.md) for the full reasoning
behind this shape (why a diamond and not a chain, why Stalker is a fresh
agent instead of reusing the built-in `scout`, why the MCP tools are scoped
the way they are).

## The cast

- **Shadowbroker** — orchestrator. The one you actually talk to. Scopes
  your request, delegates, reviews what comes back, never edits files or
  runs commands itself.
- **Weaver** — planner. Turns a request into a detailed, unambiguous,
  step-by-step plan written to `.opencode/plans/<slug>.md`. Read-only.
- **Stalker** — external researcher. Looks up current library/API docs
  (`context7`) and real-world code (`gh_grep`), or clones a dependency into
  a local cache to read its actual source. Never touches your project code.
- **Phantom** — executor. Executes Weaver's plan exactly as written. Never
  re-plans, never expands scope. Stops and reports back if genuinely
  blocked instead of guessing.

None of the three subagents can delegate further — this is enforced via
OpenCode's `permission.task` config, not just prompt instructions.

## Requirements

- [OpenCode](https://opencode.ai/docs) installed (`opencode --version` to
  check)
- [`jq`](https://jqlang.org/) — used by the installer to merge config
  (`brew install jq`)

## Install

```bash
git clone <this-repo-url> shadowbroker-kit
cd shadowbroker-kit
./install.sh              # installs globally: ~/.config/opencode
# or
./install.sh --local      # installs into the current project: .opencode

./install.sh --dry-run    # preview changes without writing anything
```

Global install makes the agents available in every project. Local install
scopes them to the current repo only (useful if you want project-specific
tuning).

Re-running `install.sh` is safe/idempotent — it overwrites the agent `.md`
files with this repo's versions and re-merges the MCP config fragment.

### What gets installed

- `agents/*.md` → copied to `<target>/agents/`
- `config/opencode.mcp.jsonc` → deep-merged into `<target>/opencode.jsonc`
  (sets `default_agent` to `shadowbroker`, registers the `context7` and
  `gh_grep` MCP servers, disables their tools globally, re-enables them only
  for `stalker`)

**Note:** the merge step parses your existing `opencode.jsonc` with `jq`,
which means any `//` comments in it won't survive a re-run. Keep
comments/notes in this README or `docs/` instead of relying on inline config
comments surviving reinstalls.

## Verify

```bash
opencode agent list
# should include: shadowbroker (primary), weaver (subagent),
#                 stalker (subagent), phantom (subagent)
```

## Customize

- **Models per agent**: none are pinned yet — subagents inherit whichever
  model invoked them. Add a `model: provider/model-id` line to any agent's
  frontmatter to override (e.g. a stronger model on `weaver`, a fast one on
  `phantom`).
- **Context7 rate limits**: the free tier works out of the box. For higher
  limits, sign up at [context7.com](https://context7.com), set
  `CONTEXT7_API_KEY` in your environment, and uncomment the `headers` line
  in `config/opencode.mcp.jsonc` before installing.

## Uninstall

Remove the four files from `<target>/agents/` and manually delete the
`default_agent`, `mcp.context7`, `mcp.gh_grep`, `tools.context7*`,
`tools.gh_grep*`, and `agent.stalker` keys from `<target>/opencode.jsonc`.

## For AI agents: how to apply this repo

If you (an AI coding agent) are asked to "install", "apply", or "bootstrap"
this repo:

1. Confirm `opencode` and `jq` are available (`opencode --version`, `jq
   --version`). If `jq` is missing, install it first
   (`brew install jq` on macOS).
2. Run `./install.sh` from the repo root for a global install, or
   `./install.sh --local` if the user wants it scoped to the current
   project only. Use `./install.sh --dry-run` first if you want to show the
   user what would change before writing anything.
3. Verify with `opencode agent list` — you should see `shadowbroker`
   (primary), and `weaver`, `stalker`, `phantom` (subagents).
4. Do not hand-copy individual files or hand-edit the user's
   `opencode.jsonc` yourself — use `install.sh` so the JSON merge stays
   consistent and idempotent.
5. If the user already has custom keys in their `opencode.jsonc`
   (providers, other MCP servers, other agents), the merge preserves them —
   only `default_agent`, `mcp.context7`, `mcp.gh_grep`, `tools.context7*`,
   `tools.gh_grep*`, and `agent.stalker` are added/overwritten. If the user
   already had a different `default_agent` set, tell them this will
   overwrite it to `shadowbroker` and confirm that's what they want. Mention
   that inline `//` comments in their existing `opencode.jsonc` will be
   stripped by the merge.

## Roadmap

- [ ] Skills for stack-specific conventions (`go-dev`, `react-dev`,
      `db-architect`, `docker-ops`) — loaded on-demand by Weaver/Phantom
      rather than as separate specialist agents. Not written yet.
- [ ] Model tiering per agent once a default provider/model set is decided.
- [ ] Optional npm-publishable installer (`npx <name> install`) if this
      grows beyond personal use.

## License

MIT — do whatever you want with it.
