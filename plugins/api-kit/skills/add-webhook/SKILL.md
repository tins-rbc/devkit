---
name: add-webhook
description: Add a webhook endpoint for an outside provider such as Stripe, WhatsApp or GitHub to a layered FastAPI project, with signature verification and safe handling of repeated deliveries. Use when asked to add, receive or handle a webhook or provider callback.
argument-hint: <provider> [events to handle]
---

# Add a webhook

Input: `$ARGUMENTS`, for example `stripe invoice.paid`.

## Steps

1. Read `src/app/api/webhooks/__init__.py`, `src/core/config/settings.py` and any existing provider.
2. Check the provider's current docs for the signature header, the signing method, the event id and
   how it retries. Don't rely on memory for these.
3. Send a plan: URL, events, what each event does, the new setting, and how repeats are handled.
   Wait for the user to type `confirm`.
4. Write the code below, changing the signature check to match the provider.
5. Run the checks under "Done when".

## 1. Setting

Add the secret to `Settings` without a default, and a placeholder to `.env.example`:

```python
    ACME_WEBHOOK_SECRET: str
```

The app won't start until the real `.env` has this value, so tell the user to add it.

## 2. Service: `src/app/api/webhooks/<provider>/service.py`

```python
import hashlib
import hmac
import json

from fastapi import HTTPException, status
from loguru import logger

from src.core.config.settings import settings
from src.core.interface.service import IService


class AcmeWebhookService(IService):
    service_name = "AcmeWebhookService"

    async def handle_event(self, body: bytes, signature: str | None) -> None:
        expected = hmac.new(
            settings.ACME_WEBHOOK_SECRET.encode(), body, hashlib.sha256
        ).hexdigest()
        if not signature or not hmac.compare_digest(expected.encode(), signature.encode()):
            raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid signature")

        event = json.loads(body)
        match event["type"]:
            case "invoice.paid":
                ...  # call the feature's service
            case _:
                logger.info(f"Acme webhook ignored: {event['type']}")
```

## 3. Route: `src/app/api/webhooks/<provider>/routes.py`

```python
from typing import Annotated

from fastapi import APIRouter, Header, Request

from src.app.api.webhooks.acme.service import AcmeWebhookService

router = APIRouter(prefix="/acme")

acme_webhook_service = AcmeWebhookService()


@router.post("")
async def acme_webhook(
    request: Request, x_acme_signature: Annotated[str | None, Header()] = None
):
    await acme_webhook_service.handle_event(await request.body(), x_acme_signature)
    return {"received": True}
```

Add an empty `__init__.py` to the provider folder.

## 4. Register: `src/app/api/webhooks/__init__.py`

```python
from .acme.routes import router as acme_router

router.include_router(acme_router)
```

The URL is `/webhooks/acme`.

## Rules

- Verify the signature on the raw body before parsing it. Parsing and re-encoding JSON changes the
  bytes. Use the provider's official SDK check if the project already has that SDK.
- Don't use `CurrentUser`: providers have no session. The signature is the authentication.
- Providers send the same event more than once. Make the work safe to repeat, or store the event id
  under a unique constraint and skip ids already seen.
- Return 2xx for events you ignore, or the provider keeps retrying.
- Don't log the full payload, signature or secret.
- If the work is slow, answer first and do it in `src/app/workers/`.

## Done when

```bash
uv run ruff check . --exclude src/db/alembic/versions
uv run python -c "import main"
```

- Both commands pass, apart from lint errors that were there before (report those, don't fix them).
- A request with a wrong or missing signature gets 401.
- The reply gives the URL to enter at the provider and the new `.env` setting.
