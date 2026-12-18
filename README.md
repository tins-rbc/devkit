# devkit

A Claude Code plugin marketplace.

## Plugins

| Plugin | What it does |
|---|---|
| `api-kit` | Rules and skills for layered FastAPI + SQLAlchemy backends. Skills: `add-feature`, `add-endpoint`, `add-model`, `add-webhook`, `add-command`, `create-branch`. Agent: `api-reviewer` |

## Layout

```
.claude-plugin/marketplace.json   # lists every plugin in this repo
plugins/<plugin-name>/            # one folder per plugin
```

## Adding a plugin

1. Create `plugins/<plugin-name>/` with `.claude-plugin/plugin.json`, `README.md` and `LICENSE`. Put `skills/`, `agents/`, `commands/`, `hooks/` and `.mcp.json` next to `.claude-plugin/`, not inside it.
2. Add an entry to `plugins` in `.claude-plugin/marketplace.json`, with the same `name` as the folder and `plugin.json`, and `source` set to `./plugins/<plugin-name>`.
3. Run `claude plugin validate .`

## Installing

In Claude Code:

```
/plugin install api-kit --marketplace tins-rbc/devkit
```

Or from a terminal:

```bash
claude plugin marketplace add tins-rbc/devkit
claude plugin install api-kit@devkit
```
