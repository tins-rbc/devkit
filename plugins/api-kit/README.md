# api-kit

Rules and skills for layered FastAPI + SQLAlchemy backends (router, service, repository).

## Install

```
/plugin install api-kit --marketplace tins-rbc/devkit
```

## Skills

| Skill | What it does |
|---|---|
| `/api-kit:add-feature` | Builds a new resource from model to registered routes |
| `/api-kit:add-endpoint` | Adds an endpoint to an existing feature |
| `/api-kit:add-model` | Adds or changes a table and picks a safe migration |
| `/api-kit:add-webhook` | Adds a provider webhook with a signature check |
| `/api-kit:add-command` | Adds a `uv run <name>` command |
| `/api-kit:create-branch` | Creates `feature/FEAT-<id>-<title>` from the latest `development` |

## Agents

| Agent | What it does |
|---|---|
| `api-reviewer` | Reviews backend code layer by layer and reports problems without changing code |

## Rules

`rules/CLAUDE.md` holds the layer and code rules, the reply format and the git branch flow
(`development -> uat -> main`). It is loaded at the start of every chat by `hooks/`, but only in projects whose
`pyproject.toml` mentions FastAPI.

## Layout

```
.claude-plugin/plugin.json    # plugin name, description, author
skills/<name>/SKILL.md        # what the skill does, step by step
skills/<name>/references/     # longer docs and templates, read only when SKILL.md points to them
skills/<name>/scripts/        # scripts the skill runs
agents/<name>.md              # agents, each working in its own context
commands/<name>.md            # slash commands
rules/CLAUDE.md               # rules for every chat
hooks/                        # loads rules/CLAUDE.md
.mcp.json                     # MCP servers
```
