---
name: add-feature
description: Add a complete backend feature to a layered FastAPI + SQLAlchemy project, from model and repository to service, schema, routes and router registration. Use when asked to add a new feature, resource, entity or CRUD API that doesn't exist yet. For one more endpoint on an existing feature use add-endpoint.
argument-hint: <area>/<feature> [fields] [endpoints]
---

# Add a backend feature

Input: `$ARGUMENTS`, for example `catalog/product name sku price`.

- Area or fields missing: ask for them.
- Endpoints missing: plan **create** and **get one** only.

## Steps

1. Read one existing feature in the same area, `src/app/api/__init__.py` and
   `src/db/models/__init__.py`. If the code there differs from the templates below, follow the code.
2. Send a plan listing the files, fields, endpoints and who may call them. Wait for the user to
   type `confirm`.
3. Write the files in the order below. Extend a file that already exists; never overwrite it.
4. Run the checks under "Done when".

The templates show a `product` feature in the `catalog` area. All paths are relative to the backend
folder.

## Naming

| Thing | Example |
|---|---|
| Model / table | `Product` / `products` |
| Model and repository files | `src/db/models/product.py`, `src/db/repository/product.py` |
| Feature folder | `src/app/api/catalog/product/` |
| Repository methods | `fetch_*`, `insert_*`, `update_*`, `delete_*` |
| Service methods | `get_*`, `list_*`, `create_*`, `update_*`, `delete_*` |
| Schemas | `CreateProductRequest`, `CreateProductResponse`, `GetProductResponse` |
| Router | prefix `/products`, tag `catalog-product`, instance `product_service` |

## 1. Model: `src/db/models/product.py`

```python
from sqlalchemy import String
from sqlalchemy.orm import Mapped, mapped_column

from src.core.config.db import Base


class Product(Base):
    __tablename__ = "products"

    name: Mapped[str] = mapped_column(String(100))
    sku: Mapped[str] = mapped_column(String(50), unique=True, index=True)
```

Don't redeclare the columns `Base` provides. If the other models set a Postgres schema in
`__table_args__`, do the same. Import the model in `src/db/models/__init__.py` and add it to
`__all__`. For foreign keys, indexes and other column types, see the `add-model` skill.

## 2. Repository: `src/db/repository/product.py`

```python
from sqlalchemy import select
from sqlalchemy.orm import Session

from src.core.decorator.db import inject_db
from src.core.interface.repository import IRepository
from src.db.models import Product


class ProductRepository(IRepository):
    repository_name = "ProductRepository"

    @inject_db()
    async def fetch_product_by_uuid(self, product_uuid: str, session: Session) -> Product | None:
        stmt = select(Product).where(Product.uuid == product_uuid, Product.deleted_at.is_(None))
        return session.scalars(stmt).first()

    @inject_db()
    async def fetch_product_by_sku(self, sku: str, session: Session) -> Product | None:
        """Includes deleted products: their sku still holds the unique constraint."""
        return session.scalars(select(Product).where(Product.sku == sku)).first()

    @inject_db()
    async def insert_product(self, data: dict, created_by: int, session: Session) -> Product:
        product = Product(**data, created_by=created_by)
        session.add(product)
        session.flush()
        session.refresh(product)
        return product
```

`flush()` fills in the id and `refresh()` loads the database defaults. Both must happen before the
decorator closes the session.

## 3. Schema: `src/app/api/catalog/product/schema.py`

```python
from pydantic import BaseModel, ConfigDict, Field


class CreateProductRequest(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    sku: str = Field(min_length=1, max_length=50)


class CreateProductResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    uuid: str
    name: str
    sku: str


class GetProductResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    uuid: str
    name: str
    sku: str
    is_active: bool
```

Match `max_length` to the column size. Never put password hashes, tokens or other secrets in a
response schema.

## 4. Service: `src/app/api/catalog/product/service.py`

```python
from fastapi import HTTPException, status
from sqlalchemy.exc import IntegrityError

from src.app.api.catalog.product.schema import CreateProductRequest
from src.core.interface.service import IService
from src.db.models import Product
from src.db.repository.product import ProductRepository


class ProductService(IService, ProductRepository):
    service_name = "ProductService"

    async def create_product(self, current_user: dict, payload: CreateProductRequest) -> Product:
        if await self.fetch_product_by_sku(payload.sku):
            raise HTTPException(status.HTTP_409_CONFLICT, "SKU already exists")
        try:
            return await self.insert_product(
                payload.model_dump(), created_by=current_user["user_id"]
            )
        except IntegrityError as exc:  # a parallel request took the sku
            raise HTTPException(status.HTTP_409_CONFLICT, "SKU already exists") from exc

    async def get_product(self, product_uuid: str) -> Product:
        product = await self.fetch_product_by_uuid(product_uuid)
        if not product:
            raise HTTPException(status.HTTP_404_NOT_FOUND, "Product not found")
        return product
```

If records belong to an organization, take `organization_id` from `current_user`, never from the
request, and filter every query by it. Put role checks at the top of the service method.

## 5. Routes: `src/app/api/catalog/product/routes.py`

```python
from fastapi import APIRouter, status

from src.app.api.catalog.product.schema import (
    CreateProductRequest,
    CreateProductResponse,
    GetProductResponse,
)
from src.app.api.catalog.product.service import ProductService
from src.app.dependencies.auth import CurrentUser

router = APIRouter(prefix="/products", tags=["catalog-product"])

product_service = ProductService()


@router.post("", response_model=CreateProductResponse, status_code=status.HTTP_201_CREATED)
async def create_product(payload: CreateProductRequest, current_user: CurrentUser):
    return await product_service.create_product(current_user, payload)


@router.get("/{product_uuid}", response_model=GetProductResponse)
async def get_product(product_uuid: str, current_user: CurrentUser):
    return await product_service.get_product(product_uuid)
```

Leave out `CurrentUser` only when the user said the endpoint is public. Add an empty `__init__.py`
to each new folder.

## 6. Register: `src/app/api/__init__.py`

```python
from .catalog.product.routes import router as catalog_product_router

router.include_router(catalog_product_router, prefix="/catalog")
```

## Done when

```bash
uv run ruff check . --exclude src/db/alembic/versions
uv run python -c "import main"
```

- Both commands pass, apart from lint errors that were there before (report those, don't fix them).
- The reply lists the files created or changed and the new endpoints.
- The reply tells the user the table needs a migration. Don't run `uv run migrate` yourself: it
  changes the real database.
