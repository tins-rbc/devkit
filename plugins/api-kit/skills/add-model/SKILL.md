---
name: add-model
description: Add or change a SQLAlchemy model in a layered FastAPI project and plan its Alembic migration safely. Use when asked to add a table, column, foreign key, index or constraint, rename or drop a column, or create a migration, without building API endpoints.
argument-hint: <table> [columns or change]
---

# Add or change a model

Input: `$ARGUMENTS`, for example `product add category_id foreign key to categories`.

## Steps

1. Read `src/core/config/db.py` (`Base`), `src/db/models/__init__.py` and two existing models.
2. Work out the change and its migration route from the table below.
3. Send a plan: columns, types, nullability, constraints, and what happens to existing rows. Wait
   for the user to type `confirm`.
4. Edit the model and export it from `src/db/models/__init__.py` (import and `__all__`).
5. Run the checks under "Done when", then tell the user which migration step to run.

## Model rules

- Inherit `Base`. Don't redeclare `id`, `uuid`, `is_active`, `created_at`, `updated_at`,
  `created_by`, `updated_by` or `deleted_at`.
- Nullability comes from the type: `Mapped[str]` is NOT NULL, `Mapped[str | None]` is nullable.
- Give every `String` a length. Use `Text` for unlimited text, `Numeric` for money and
  `DateTime(timezone=True)` for times.
- Index foreign keys and columns used in filters.
- Use `server_default` for defaults, so existing rows and raw SQL inserts get them too.
- If the project has a `Schema` enum in `src/core/constants/db.py`, set the table's schema and use
  it in foreign keys.

```python
from decimal import Decimal

from sqlalchemy import BigInteger, ForeignKey, Numeric, String, Text
from sqlalchemy.orm import Mapped, mapped_column

from src.core.config.db import Base
from src.core.constants.db import Schema


class Product(Base):
    __tablename__ = "products"
    __table_args__ = {"schema": Schema.EHR}  # the project's own schema name

    name: Mapped[str] = mapped_column(String(100))
    description: Mapped[str | None] = mapped_column(Text)
    price: Mapped[Decimal] = mapped_column(Numeric(12, 2), server_default="0")
    category_id: Mapped[int] = mapped_column(
        BigInteger, ForeignKey(f"{Schema.EHR}.categories.id"), index=True
    )
```

For a table without a Postgres schema, drop `__table_args__` and use `ForeignKey("categories.id")`.

To combine constraints with a schema, make `__table_args__` a tuple that ends with the dict:
`(UniqueConstraint("category_id", "name"), {"schema": Schema.EHR})`.

## Choosing the migration

`uv run migrate` clears the migration history, deletes every file in `src/db/alembic/versions/`,
autogenerates one migration from the difference between the models and the real database, and
applies it immediately.

| Change | What to do |
|---|---|
| New table, or new nullable column | `uv run migrate` is safe for the data |
| New NOT NULL column on a table with rows | Add a `server_default`, or the migration fails |
| Renamed table or column | Never use `uv run migrate`: it drops the old one and loses its data. Write the migration by hand |
| Dropped column or table, or narrower type | Data is lost. Say so in the plan and get a clear yes |

For a hand-written rename, create an empty revision with
`uv run alembic revision -m "rename product title to name"` and fill it in:

```python
def upgrade() -> None:
    op.alter_column("products", "title", new_column_name="name", schema="ehr")


def downgrade() -> None:
    op.alter_column("products", "name", new_column_name="title", schema="ehr")
```

The user applies it with `uv run alembic upgrade head`.

Creating a revision file is part of the plan. Running `uv run migrate` or `alembic upgrade` changes
the real database, so only do that when the user explicitly asks.

## Done when

```bash
uv run ruff check . --exclude src/db/alembic/versions
uv run python -c "import main"
```

- Both commands pass, apart from lint errors that were there before (report those, don't fix them).
- The model is exported from `src/db/models/__init__.py`.
- If ruff reports `RUF012` on `__table_args__` and the other models have the same error, keep their
  style and mention it.
- The reply names the migration command to run and any data that would be lost.
