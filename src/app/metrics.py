from fastapi import FastAPI
from prometheus_fastapi_instrumentator import Instrumentator


# Local-only: /metrics feeds the docker-compose Prometheus. AWS uses CloudWatch Container Insights.
def setup_metrics(app: FastAPI) -> None:
    Instrumentator().instrument(app).expose(app, endpoint="/metrics")
