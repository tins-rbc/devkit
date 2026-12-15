# API rules (api-kit)

These rules apply to the FastAPI backend in this project: FastAPI, SQLAlchemy 2.0 (sync engine,
psycopg 3), Alembic, Pydantic v2, Redis and Loguru, managed with uv. Run commands from the folder
that holds the backend's `pyproject.toml`. If the project's own AGENTS.md or CLAUDE.md says
something different, follow the project.

## Working agreement

- Do only what was asked. Suggest extra helpers, endpoints, refactors or fixes in the reply
  instead of writing them.
- Never create, edit or delete backend code without confirmation. First send a plan: what will
  change, which files, and why. End it by asking the user to type `confirm`, and start only after
  they reply `confirm`. "ok", "yes" or "go ahead" is not approval: ask again or revise the plan.
- A `confirm` covers only the plan it answered. Changed or extra scope needs a new plan and a new
  `confirm`.
- Start every reply about the backend with its type: **Implementation** if code was written or
  changed, otherwise **Planning**.

## Use the matching skill

When a request matches a row, load that skill with the Skill tool before planning or writing code,
even if the user didn't name it. Prefer it over a similar skill from elsewhere.

| The user wants to | Skill |
|---|---|
| Add a new resource or CRUD API | `api-kit:add-feature` |
| Add an endpoint to an existing feature | `api-kit:add-endpoint` |
| Add or change a table, column or migration, without endpoints | `api-kit:add-model` |
| Receive a webhook from a provider | `api-kit:add-webhook` |
| Add a `uv run <name>` command | `api-kit:add-command` |
| Check or review backend code against the rules | `api-kit:check-api` |

## Layers

```
routes.py -> service.py -> src/db/repository/<table>.py -> DB
```

| Layer | Location | Does |
|---|---|---|
| Router | `src/app/api/<area>/<feature>/routes.py` | Request and response only. Calls one service method |
| Schema | `src/app/api/<area>/<feature>/schema.py` | Pydantic models, `<Action>Request` / `<Action>Response` |
| Service | `src/app/api/<area>/<feature>/service.py` | All business logic, permission checks and HTTP errors |
| Repository | `src/db/repository/<table>.py` | All DB operations, no business logic |
| Model | `src/db/models/<table>.py` | SQLAlchemy ORM models |

Agents, tools, MCP and workers call services, never repositories or the DB.

## Repositories

- Extend `IRepository` and set `repository_name`.
- Every DB method has `@inject_db()` and takes `session: Session` as its last parameter. Callers
  don't pass `session`, except tests and batch jobs that share one and own the commit.
- Methods are `async def`, but the session is sync: no `await` on `session.execute(...)`,
  `session.get(...)` or `session.flush()`.
- `@inject_db()` commits, rolls back and closes. Never call `session.commit()` in a repository.
- Each repository call is its own transaction. Writes that must succeed or fail together go in one
  repository method.
- Deletes are soft: set `deleted_at`, and filter on `deleted_at.is_(None)` when reading.

## Services

- Extend `IService` and every repository they need, and set `service_name`:
  `class UserService(IService, UserRepository)`. Call repository methods as `self.fetch_*`.
- Raise `HTTPException` here, not in routes or repositories. Never touch the session.

## Routers

- Define `router = APIRouter(prefix=..., tags=[...])` and a module-level service instance.
- Register features in `src/app/api/__init__.py` with the area prefix, and webhook providers in
  `src/app/api/webhooks/__init__.py`. URLs have no `/api` prefix.
- Protect a route with `current_user: CurrentUser` from `src.app.dependencies.auth`.

## Models and migrations

- Inherit `Base` from `src.core.config.db`. It already adds `id`, `uuid`, `is_active`,
  `created_at`, `updated_at`, `created_by`, `updated_by` and `deleted_at`.
- Export every model from `src/db/models/__init__.py`, or Alembic won't see it.
- Never run `uv run migrate` without the user's OK. It deletes the old migration files and applies
  a new one to the real database at once, and a rename becomes drop + add, which loses data.

## Style

- Absolute imports from `src`. Relative imports only inside the same package.
- Log with `from loguru import logger`.
- No hardcoded secrets or URLs. Read `settings` from `src.core.config.settings`; put placeholders
  only in `.env.example`.
- Every Python folder has an `__init__.py`.

## After every code change

```bash
uv run ruff check . --exclude src/db/alembic/versions
uv run python -c "import main"
```

Fix everything these report in the code you changed before calling the work done. Report errors
that were there before; don't fix them unasked. When the structure or commands change,
update the project's docs (AGENTS.md, README.md) too.
