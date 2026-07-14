import pytest
from pydantic import ValidationError

from proofmesh_inference.schemas import InferenceResponse


REQUEST_ID = "0x" + "11" * 32
OUTPUT_COMMITMENT = "0x" + "22" * 32
MODEL_COMMITMENT = "0x" + "33" * 32
SIGNATURE = "0x" + "44" * 65


def test_inference_response_schema_accepts_signed_payload() -> None:
    response = InferenceResponse(
        request_id=REQUEST_ID,
        result={"text": "deterministic output"},
        output_commitment=OUTPUT_COMMITMENT.upper().replace("X", "x"),
        model_commitment=MODEL_COMMITMENT,
        nonce=7,
        deadline=123456789,
        signature=SIGNATURE,
    )

    assert response.request_id == REQUEST_ID
    assert response.result == {"text": "deterministic output"}
    assert response.output_commitment == OUTPUT_COMMITMENT
    assert response.model_commitment == MODEL_COMMITMENT
    assert response.nonce == 7
    assert response.deadline == 123456789
    assert response.signature == SIGNATURE


def test_inference_response_schema_rejects_malformed_output_commitment() -> None:
    with pytest.raises(ValidationError):
        InferenceResponse(
            request_id=REQUEST_ID,
            result={},
            output_commitment="0x1234",
            model_commitment=MODEL_COMMITMENT,
            nonce=0,
            deadline=1,
            signature=SIGNATURE,
        )


def test_inference_response_schema_rejects_malformed_signature() -> None:
    with pytest.raises(ValidationError):
        InferenceResponse(
            request_id=REQUEST_ID,
            result={},
            output_commitment=OUTPUT_COMMITMENT,
            model_commitment=MODEL_COMMITMENT,
            nonce=0,
            deadline=1,
            signature="0x1234",
        )


def test_inference_response_schema_rejects_extra_fields() -> None:
    with pytest.raises(ValidationError):
        InferenceResponse(
            request_id=REQUEST_ID,
            result={},
            output_commitment=OUTPUT_COMMITMENT,
            model_commitment=MODEL_COMMITMENT,
            nonce=0,
            deadline=1,
            signature=SIGNATURE,
            unexpected=True,
        )
