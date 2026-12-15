---
name: check-api
description: Check backend code in a layered FastAPI + SQLAlchemy project against the api-kit rules (layers, repositories, auth, migrations, secrets) and report violations without changing code. Use when asked to check, review or audit API code against the project's conventions, or before committing backend changes.
argument-hint: "[path, feature or nothing for uncommitted changes]"
---

# Check API code against the rules

Input: `$ARGUMENTS`. If empty, check the uncommitted backend changes (`git status` and `git diff`,
including new untracked files). If there are none, ask what to check.

This skill only reports. Don't edit anything; fixes need a plan and the user's `confirm`.

## Steps

1. Run the automatic checks from the backend folder and keep their output:

   ```bash
   uv run ruff check . --exclude src/db/alembic/versions
   uv run python -c "import main"
   ```

2. Read every file in scope, plus the repository and service each one calls.
3. Go through the checklist. Confirm each problem in the code before reporting it.

## Checklist

**Layers**
- Routes only call a service and return. No logic, DB calls or `HTTPException`.
- Services don't use `Session`, `select` or `session.*`.
- Repositories hold no business rules and raise no HTTP errors.
- Agents, tools, MCP and workers call services only.

**Repositories**
- Every DB method has `@inject_db()` and takes `session` last. Redis-only methods don't need it.
- No `await` on `session.*`, and no `session.commit()`.
- Reads filter out `deleted_at`, unless including deleted rows is intended.
- Writes that belong together are in one method.
- `session.refresh()` runs after an update whose result is returned.

**Services**
- Extends `IService` and its repositories, and sets `service_name`.
- No service method has the same name as an inherited repository method.

**Access and data**
- Every non-public route has `CurrentUser`, and role checks are in the service.
- Organization data is filtered by `organization_id` from `current_user`, not from the request.
- Response schemas contain no password hashes, tokens or secrets.
- No hardcoded secrets or URLs, and no real values in `.env.example`.

**Wiring**
- New routers are registered in `src/app/api/__init__.py` or `src/app/api/webhooks/__init__.py`.
- New models are exported from `src/db/models/__init__.py`.
- Imports are absolute from `src`, and new folders have an `__init__.py`.
- A model change comes with a note on its migration, especially a rename or drop.

## Report

Start with the result of the two commands. Then list the problems, most serious first (access and
data loss, then bugs, then conventions), each with `file:line`, what is wrong and the fix in one
line. If there are none, say so. End by asking which ones to fix.

## Done when

- Every file in scope was read and both commands were run.
- No code was changed.
