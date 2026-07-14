"""ProofMesh FastAPI inference service package."""

from proofmesh_inference.model import DeterministicMockModel, MockInferenceResult
from proofmesh_inference.schemas import InferenceRequest, InferenceResponse

__all__ = [
    "DeterministicMockModel",
    "InferenceRequest",
    "InferenceResponse",
    "MockInferenceResult",
    "__version__",
]

__version__ = "0.1.0"
