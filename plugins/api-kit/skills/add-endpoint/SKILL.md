---
name: add-endpoint
description: Add one or more endpoints to an existing feature in a layered FastAPI + SQLAlchemy project, such as a paginated list, search, partial update, soft delete or custom action. Use when asked to add an API route, endpoint, list, filter, pagination, update or delete to a feature that already exists. For a new resource use add-feature.
argument-hint: <METHOD> <path> [what it does]
---

# Add an endpoint

Input: `$ARGUMENTS`, for example `GET /catalog/products paginated list with search`.

## Steps

1. Read the feature's `routes.py`, `service.py` and `schema.py`, and the table's repository.
2. Reuse a repository method if one already does the job.
3. Send a plan: method, URL, request, response, errors, who may call it, and the files that change.
   Wait for the user to type `confirm`.
4. Write the repository method, then the schema, service method and route, matching the style of the
   code around them.
5. Run the checks under "Done when".

## Choosing the shape

| Action | Route | Success | Schemas |
|---|---|---|---|
| List | `GET ""` | 200 | `List<X>sItem`, `List<X>sResponse` |
| Get one | `GET "/{x_uuid}"` | 200 | `Get<X>Response` |
| Create | `POST ""` | 201 | `Create<X>Request`, `Create<X>Response` |
| Partial update | `PATCH "/{x_uuid}"` | 200 | `Update<X>Request`, `Update<X>Response` |
| Delete | `DELETE "/{x_uuid}"` | 204 | none |
| Action | `POST "/{x_uuid}/<verb>"` | 200 | `<Verb><X>Request` if it has a body, `<Verb><X>Response` |

Declare fixed paths such as `/count` before `/{x_uuid}`, or FastAPI matches the wrong route.

Errors are raised in the service: 401 not signed in, 403 not allowed, 404 not found, 409 conflict,
422 invalid reference.

The examples below extend a `product` feature. They show only the new code and the imports it needs.

## Paginated list with search

Repository:

```python
from sqlalchemy import func, or_, select

    @inject_db()
    async def fetch_products_page(
        self, search: str | None, offset: int, limit: int, session: Session
    ) -> tuple[list[Product], int]:
        """One page of not deleted products, newest first, and the total for the same filters."""
        filters = [Product.deleted_at.is_(None)]
        if search:
            filters.append(
                or_(
                    Product.name.icontains(search, autoescape=True),
                    Product.sku.icontains(search, autoescape=True),
                )
            )
        total = session.scalar(select(func.count()).select_from(Product).where(*filters))
        stmt = (
            select(Product)
            .where(*filters)
            .order_by(Product.created_at.desc(), Product.id.desc())
            .offset(offset)
            .limit(limit)
        )
        return list(session.scalars(stmt).all()), total or 0
```

Always finish `order_by` with `id`, so rows with equal values keep a stable order across pages.

Schema:

```python
class ListProductsItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    uuid: str
    name: str
    sku: str


class ListProductsResponse(BaseModel):
    items: list[ListProductsItem]
    total: int
    page: int
    page_size: int
    total_pages: int
```

Service:

```python
from math import ceil

    async def list_products(
        self, page: int, page_size: int, search: str | None
    ) -> ListProductsResponse:
        search = search.strip() if search else None
        rows, total = await self.fetch_products_page(
            search or None, offset=(page - 1) * page_size, limit=page_size
        )
        return ListProductsResponse(
            items=rows,
            total=total,
            page=page,
            page_size=page_size,
            total_pages=ceil(total / page_size),
        )
```

Return the response schema and pass `rows` to it directly. Don't loop over them or call
`model_validate` on each one: Pydantic converts the whole list, because `ListProductsItem` has
`from_attributes=True`.

Route:

```python
from typing import Annotated

from fastapi import Query

@router.get("", response_model=ListProductsResponse)
async def list_products(
    current_user: CurrentUser,
    page: Annotated[int, Query(ge=1)] = 1,
    page_size: Annotated[int, Query(ge=1, le=100)] = 20,
    search: Annotated[str | None, Query(max_length=255)] = None,
):
    return await product_service.list_products(page, page_size, search)
```

## Partial update

Repository:

```python
    @inject_db()
    async def update_product(
        self, product_uuid: str, data: dict, updated_by: int, session: Session
    ) -> Product | None:
        """Update the given columns of a not deleted product. None if not found."""
        stmt = select(Product).where(Product.uuid == product_uuid, Product.deleted_at.is_(None))
        product = session.scalars(stmt).first()
        if not product:
            return None
        for field, value in data.items():
            setattr(product, field, value)
        product.updated_by = updated_by
        session.flush()
        session.refresh(product)
        return product
```

Without `refresh()`, reading `updated_at` after the session closes raises `DetachedInstanceError`.

Schema, where every field is optional but a NOT NULL column can't be set to null:

```python
from typing import Self

from pydantic import model_validator

class UpdateProductRequest(BaseModel):
    """Partial update: only the fields sent are changed."""

    name: str | None = Field(default=None, min_length=1, max_length=100)

    @model_validator(mode="after")
    def reject_nulls(self) -> Self:
        for field in ("name",):  # NOT NULL columns
            if field in self.model_fields_set and getattr(self, field) is None:
                raise ValueError(f"{field} cannot be null.")
        return self


class UpdateProductResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    uuid: str
    name: str
    sku: str
```

Service. `exclude_unset=True` keeps fields the client didn't send from being overwritten:

```python
    async def update_product_details(
        self, current_user: dict, product_uuid: str, payload: UpdateProductRequest
    ) -> Product:
        product = await self.update_product(
            product_uuid,
            payload.model_dump(exclude_unset=True),
            updated_by=current_user["user_id"],
        )
        if not product:
            raise HTTPException(status.HTTP_404_NOT_FOUND, "Product not found")
        return product
```

A service inherits its repository, so a service method must not have the same name as a repository
method. It would override it and call itself.

Route:

```python
@router.patch("/{product_uuid}", response_model=UpdateProductResponse)
async def update_product(
    product_uuid: str, payload: UpdateProductRequest, current_user: CurrentUser
):
    return await product_service.update_product_details(current_user, product_uuid, payload)
```

If an updated column is unique, catch `IntegrityError` in the service and raise 409.

## Soft delete

Repository:

```python
from sqlalchemy import func, update

    @inject_db()
    async def delete_product(self, product_uuid: str, deleted_by: int, session: Session) -> bool:
        """Soft delete. False if the product doesn't exist or is already deleted."""
        stmt = (
            update(Product)
            .where(Product.uuid == product_uuid, Product.deleted_at.is_(None))
            .values(deleted_at=func.now(), updated_by=deleted_by)
            .returning(Product.id)
        )
        return session.scalar(stmt) is not None
```

Service:

```python
    async def remove_product(self, current_user: dict, product_uuid: str) -> None:
        if not await self.delete_product(product_uuid, deleted_by=current_user["user_id"]):
            raise HTTPException(status.HTTP_404_NOT_FOUND, "Product not found")
```

Route:

```python
@router.delete("/{product_uuid}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_product(product_uuid: str, current_user: CurrentUser):
    await product_service.remove_product(current_user, product_uuid)
```

## Done when

```bash
uv run ruff check . --exclude src/db/alembic/versions
uv run python -c "import main"
```

- Both commands pass, apart from lint errors that were there before (report those, don't fix them).
- Only the requested endpoints were added.
- The reply gives each endpoint's method, URL and possible errors.
