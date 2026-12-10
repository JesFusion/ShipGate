import json
import boto3
from functools import lru_cache
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    app_env: str = "local"
    db_host: str = "postgres"
    db_port: int = 5432
    db_name: str = "shipgate"
    db_user: str = "shipgate"
    db_password: str = "local-dev-only-password"
    log_level: str = "INFO"
    aws_region: str = "us-east-1"
    ssm_parameter_prefix: str = "/shipgate/prod"

    @property
    def database_url(self) -> str:
        return f"postgresql+psycopg2://{self.db_user}:{self.db_password}@{self.db_host}:{self.db_port}/{self.db_name}"


# The task role needs ssm:GetParameter on this prefix and kms:Decrypt on the SecureString key;
# WithDecryption=True fails without the second.
def _load_from_ssm(settings: Settings) -> Settings:
    client = boto3.client(service_name="ssm", region_name=settings.aws_region)
    response = client.get_parameter(Name=f"{settings.ssm_parameter_prefix}/db", WithDecryption=True)
    db_config = json.loads(response["Parameter"]["Value"])
    return settings.model_copy(update=db_config)


# Cached per process: SSM is read once at startup, not on every request.
@lru_cache
def get_settings() -> Settings:
    settings = Settings()
    if settings.app_env == "production":
        return _load_from_ssm(settings=settings)
    return settings
