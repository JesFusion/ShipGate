import os
# Must run before src.app is imported: main.py and config.py read APP_ENV at import time.
os.environ.setdefault("APP_ENV", "test")

import pytest
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool
from fastapi.testclient import TestClient
from src.app.db import Base, get_db
from src.app.main import app


# Each test gets a fresh in-memory SQLite database; StaticPool keeps it alive across connections.
@pytest.fixture()
def db_session():
    engine = create_engine(url="sqlite:///:memory:", connect_args={"check_same_thread": False}, poolclass=StaticPool)
    Base.metadata.create_all(bind=engine)
    TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
    session = TestingSessionLocal()
    try:
        yield session
    finally:
        session.close()
        Base.metadata.drop_all(bind=engine)


@pytest.fixture()
def client(db_session):
    def _override_get_db():
        yield db_session

    app.dependency_overrides[get_db] = _override_get_db
    with TestClient(app=app) as test_client:
        yield test_client
    app.dependency_overrides.clear()
