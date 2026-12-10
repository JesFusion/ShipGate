from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, declarative_base, Session
from collections.abc import Generator
from src.app.config import get_settings

settings = get_settings()

# pool_pre_ping discards connections dropped by RDS restarts or idle timeouts, so the first
# request after one does not fail.
engine = create_engine(url=settings.database_url, pool_size=5, max_overflow=10, pool_pre_ping=True)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()


def get_db() -> Generator[Session, None, None]:
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
