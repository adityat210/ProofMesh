import re
from typing import Any, Dict, Optional

from pydantic import BaseModel, ConfigDict, Field, field_validator


_BYTES32_HEX_PATTERN = re.compile(r"^0x[0-9a-fA-F]{64}$")
_SIGNATURE_HEX_PATTERN = re.compile(r"^0x[0-9a-fA-F]{130}$")


def validate_bytes32_hex(value: str) -> str:
    if not _BYTES32_HEX_PATTERN.fullmatch(value):
        raise ValueError("must be a 0x-prefixed 32-byte hex string")
    return value.lower()


def validate_signature_hex(value: str) -> str:
    if not _SIGNATURE_HEX_PATTERN.fullmatch(value):
        raise ValueError("must be a 0x-prefixed 65-byte ECDSA signature")
    return value.lower()


class InferenceRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    request_id: str
    prompt: Optional[str] = None
    input_payload: Dict[str, Any] = Field(default_factory=dict)
    input_commitment: str
    nonce: int = Field(ge=0)
    deadline: int = Field(ge=0)

    @field_validator("request_id", "input_commitment")
    @classmethod
    def validate_commitment_fields(cls, value: str) -> str:
        return validate_bytes32_hex(value)


class InferenceResponse(BaseModel):
    model_config = ConfigDict(extra="forbid")

    request_id: str
    result: Dict[str, Any]
    output_commitment: str
    model_commitment: str
    nonce: int = Field(ge=0)
    deadline: int = Field(ge=0)
    signature: str

    @field_validator("request_id", "output_commitment", "model_commitment")
    @classmethod
    def validate_commitment_fields(cls, value: str) -> str:
        return validate_bytes32_hex(value)

    @field_validator("signature")
    @classmethod
    def validate_signature(cls, value: str) -> str:
        return validate_signature_hex(value)
