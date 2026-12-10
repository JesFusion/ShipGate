from datetime import datetime
from pydantic import BaseModel, ConfigDict
from src.app.models import DeploymentStatus


class DeploymentCreate(BaseModel):
    image_tag: str
    environment: str
    triggered_by: str


class DeploymentRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    image_tag: str
    environment: str
    status: DeploymentStatus
    triggered_by: str
    created_at: datetime


class IncidentCreate(BaseModel):
    title: str
    severity: str
    deployment_id: str | None = None


class IncidentRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    title: str
    severity: str
    deployment_id: str | None
    resolved: bool
    created_at: datetime
