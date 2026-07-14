"""ProofMesh FastAPI inference service package."""

from proofmesh_inference.commitments import generate_output_commitment, keccak256_hex
from proofmesh_inference.model import DeterministicMockModel, MockInferenceResult
from proofmesh_inference.normalization import InputNormalizationError, canonicalize_input
from proofmesh_inference.schemas import InferenceRequest, InferenceResponse

__all__ = [
    "DeterministicMockModel",
    "InputNormalizationError",
    "InferenceRequest",
    "InferenceResponse",
    "MockInferenceResult",
    "__version__",
    "canonicalize_input",
    "generate_output_commitment",
    "keccak256_hex",
]

__version__ = "0.1.0"
