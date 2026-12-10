from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from src.app.db import get_db
from src.app.models import Incident, Deployment
from src.app.schemas import IncidentCreate, IncidentRead

router = APIRouter(prefix="/incidents", tags=["incidents"])


@router.post(path="", response_model=IncidentRead, status_code=201)
def create_incident(payload: IncidentCreate, db: Session = Depends(dependency=get_db)) -> Incident:
    # Drift incidents carry no deployment_id and rollback incidents do; both flow through this check.
    if payload.deployment_id is not None:
        exists = db.get(entity=Deployment, ident=payload.deployment_id)
        if exists is None:
            raise HTTPException(status_code=400, detail="deployment_id does not reference a real deployment")
    incident = Incident(title=payload.title, severity=payload.severity, deployment_id=payload.deployment_id)
    db.add(instance=incident)
    db.commit()
    db.refresh(instance=incident)
    return incident


@router.get(path="", response_model=list[IncidentRead])
def list_incidents(db: Session = Depends(dependency=get_db)) -> list[Incident]:
    return db.query(Incident).order_by(Incident.created_at.desc()).all()


@router.post(path="/{incident_id}/resolve", response_model=IncidentRead)
def resolve_incident(incident_id: str, db: Session = Depends(dependency=get_db)) -> Incident:
    incident = db.get(entity=Incident, ident=incident_id)
    if incident is None:
        raise HTTPException(status_code=404, detail="incident not found")
    incident.resolved = True
    db.commit()
    db.refresh(instance=incident)
    return incident
