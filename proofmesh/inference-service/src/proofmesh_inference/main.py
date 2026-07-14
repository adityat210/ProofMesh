from fastapi import FastAPI
from pydantic import BaseModel, ConfigDict


class HealthResponse(BaseModel):
    model_config = ConfigDict(extra="forbid")

    service: str
    service_ready: bool
    model_id: str
    model_version: str
    model_ready: bool


app = FastAPI(title="ProofMesh Inference Service", version="0.1.0")


@app.get("/health", response_model=HealthResponse)
def health() -> HealthResponse:
    return HealthResponse(
        service="proofmesh-inference-service",
        service_ready=True,
        model_id="proofmesh-mock-model",
        model_version="0.1.0",
        model_ready=True,
    )
