from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from src.app.db import get_db
from src.app.models import Deployment
from src.app.schemas import DeploymentCreate, DeploymentRead

router = APIRouter(prefix="/deployments", tags=["deployments"])


# Called by 06-deploy-service.yml after ECS reports a stable rollout. No auth: anyone who can
# reach the public ALB can write rows to this ledger.
@router.post(path="", response_model=DeploymentRead, status_code=201)
def create_deployment(payload: DeploymentCreate, db: Session = Depends(dependency=get_db)) -> Deployment:
    deployment = Deployment(image_tag=payload.image_tag, environment=payload.environment, triggered_by=payload.triggered_by)
    db.add(instance=deployment)
    db.commit()
    db.refresh(instance=deployment)
    return deployment


@router.get(path="", response_model=list[DeploymentRead])
def list_deployments(db: Session = Depends(dependency=get_db)) -> list[Deployment]:
    return db.query(Deployment).order_by(Deployment.created_at.desc()).all()


@router.get(path="/{deployment_id}", response_model=DeploymentRead)
def get_deployment(deployment_id: str, db: Session = Depends(dependency=get_db)) -> Deployment:
    deployment = db.get(entity=Deployment, ident=deployment_id)
    if deployment is None:
        raise HTTPException(status_code=404, detail="deployment not found")
    return deployment
