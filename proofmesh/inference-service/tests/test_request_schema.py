import pytest
from pydantic import ValidationError

from proofmesh_inference.schemas import InferenceRequest


REQUEST_ID = "0x" + "11" * 32
INPUT_COMMITMENT = "0x" + "22" * 32


def test_inference_request_schema_accepts_valid_payload() -> None:
    request = InferenceRequest(
        request_id=REQUEST_ID.upper().replace("X", "x"),
        prompt="summarize this",
        input_payload={"temperature": 0, "messages": ["hello"]},
        input_commitment=INPUT_COMMITMENT,
        nonce=7,
        deadline=123456789,
    )

    assert request.request_id == REQUEST_ID
    assert request.prompt == "summarize this"
    assert request.input_payload == {"temperature": 0, "messages": ["hello"]}
    assert request.input_commitment == INPUT_COMMITMENT
    assert request.nonce == 7
    assert request.deadline == 123456789


def test_inference_request_schema_rejects_malformed_commitment() -> None:
    with pytest.raises(ValidationError):
        InferenceRequest(
            request_id="0x1234",
            input_payload={},
            input_commitment=INPUT_COMMITMENT,
            nonce=0,
            deadline=1,
        )


def test_inference_request_schema_rejects_negative_nonce() -> None:
    with pytest.raises(ValidationError):
        InferenceRequest(
            request_id=REQUEST_ID,
            input_payload={},
            input_commitment=INPUT_COMMITMENT,
            nonce=-1,
            deadline=1,
        )


def test_inference_request_schema_rejects_extra_fields() -> None:
    with pytest.raises(ValidationError):
        InferenceRequest(
            request_id=REQUEST_ID,
            input_payload={},
            input_commitment=INPUT_COMMITMENT,
            nonce=0,
            deadline=1,
            unexpected=True,
        )
