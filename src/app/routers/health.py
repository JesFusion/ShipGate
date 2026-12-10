from fastapi import APIRouter, Depends
from sqlalchemy import text
from sqlalchemy.orm import Session
from src.app.db import get_db

router = APIRouter()


# Touches the DB on purpose: a process-only check stays green while Postgres is down.
# Keep the query trivial, since a slow health check under load becomes the outage.
@router.get(path="/health")
def health_check(db: Session = Depends(dependency=get_db)) -> dict:
    db.execute(text("SELECT 1"))
    return {"status": "healthy"}
