---
name: add-command
description: Add a custom `uv run <name>` command to a FastAPI project through [project.scripts]. Use when asked to add a CLI command, management command, seed command or one-off script to the backend.
argument-hint: <command name> [what it does]
---

# Add a custom command

Input: `$ARGUMENTS`, for example `seed insert demo products`.

## Steps

1. Read `[project.scripts]` in `pyproject.toml` and the files in `src/core/commands/`.
2. Send a plan: command name, file, what it does and whether it changes data. Wait for the user to
   type `confirm`.
3. Write a function with no arguments in `src/core/commands/<group>.py`, one file per group.
4. Register it in `pyproject.toml`.
5. Run `uv sync` once, so the command exists.
6. Add the command to the project's docs (AGENTS.md, README.md).

## Template: `src/core/commands/seed.py`

```python
import asyncio
import sys


def seed() -> None:
    """Insert demo products. Used by `uv run seed`."""
    # Imported here so other commands don't need DB settings loaded.
    from src.app.api.catalog.product.service import ProductService

    try:
        count = asyncio.run(ProductService().seed_products())
    except ValueError as exc:
        sys.exit(f"Error: {exc}")
    print(f"Products inserted: {count}")
```

```toml
[project.scripts]
seed = "src.core.commands.seed:seed"
```

## Rules

- Commands call services. Business logic doesn't live in the command.
- Service methods are async, so wrap the call in a single `asyncio.run(...)`.
- Read passwords with `getpass`, never with `input` or from an argument.
- Exit with `sys.exit("Error: ...")` on failure, so the exit code isn't 0.
- A command that deletes or overwrites data asks for confirmation first.

## Done when

```bash
uv run ruff check . --exclude src/db/alembic/versions
uv run python -c "from src.core.commands.<group> import <function>"
```

- Both commands pass, apart from lint errors that were there before (report those, don't fix them).
- `uv sync` has been run.
- Run the new command yourself only if it changes no data. Otherwise give the user the command.
