from dataclasses import dataclass
from hashlib import sha256
from typing import Any

from proofmesh_inference.normalization import canonicalize_input


@dataclass(frozen=True)
class MockInferenceResult:
    model_id: str
    model_version: str
    text: str
    digest: str


@dataclass(frozen=True)
class DeterministicMockModel:
    model_id: str = "proofmesh-mock-model"
    model_version: str = "0.1.0"

    def infer_text(self, input_text: str) -> MockInferenceResult:
        payload = f"{input_text}{self.model_version}".encode("utf-8")
        return self._result_from_payload(payload)

    def infer_payload(self, input_payload: Any) -> MockInferenceResult:
        payload = canonicalize_input(input_payload) + self.model_version.encode("utf-8")
        return self._result_from_payload(payload)

    def _result_from_payload(self, payload: bytes) -> MockInferenceResult:
        digest = sha256(payload).hexdigest()
        return MockInferenceResult(
            model_id=self.model_id,
            model_version=self.model_version,
            text=digest,
            digest=digest,
        )
