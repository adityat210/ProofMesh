from fastapi.testclient import TestClient

from proofmesh_inference.main import app


def test_health_endpoint_reports_service_and_model_readiness() -> None:
    client = TestClient(app)

    response = client.get("/health")

    assert response.status_code == 200
    assert response.json() == {
        "service": "proofmesh-inference-service",
        "service_ready": True,
        "model_id": "proofmesh-mock-model",
        "model_version": "0.1.0",
        "model_ready": True,
    }
