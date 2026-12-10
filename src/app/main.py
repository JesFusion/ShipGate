import logging
import uuid
from fastapi import FastAPI, Request
from src.app.config import get_settings
from src.app.logging_config import configure_logging
from src.app.metrics import setup_metrics
from src.app.db import Base, engine
from src.app.routers import health, deployments, incidents

settings = get_settings()
configure_logging(level=settings.log_level)
logger = logging.getLogger(name="shipgate")


# Skipped under pytest (APP_ENV=test): tests swap in an in-memory engine via dependency_overrides,
# and touching the real engine here would attempt a network connection during CI.
if settings.app_env != "test":
    Base.metadata.create_all(bind=engine)

app = FastAPI(title="ShipGate", description="Deployment and incident ledger")
setup_metrics(app=app)

app.include_router(router=health.router)
app.include_router(router=deployments.router)
app.include_router(router=incidents.router)


# request_id only reaches log lines emitted through `adapter`, not the shared module logger,
# so anything logged elsewhere during a request will not carry it.
@app.middleware(middleware_type="http")
async def request_id_middleware(request: Request, call_next):
    request_id = str(uuid.uuid4())
    adapter = logging.LoggerAdapter(logger=logger, extra={"request_id": request_id})
    adapter.info(f"{request.method} {request.url.path}")
    response = await call_next(request)
    response.headers["X-Request-ID"] = request_id
    return response
