import math

import pytest

from proofmesh_inference.model import DeterministicMockModel
from proofmesh_inference.normalization import InputNormalizationError, canonicalize_input


def test_canonicalize_input_sorts_keys_and_removes_whitespace() -> None:
    first = {"b": [2, 1], "a": {"z": False, "m": None}}
    second = {"a": {"m": None, "z": False}, "b": [2, 1]}

    assert canonicalize_input(first) == b'{"a":{"m":null,"z":false},"b":[2,1]}'
    assert canonicalize_input(first) == canonicalize_input(second)


def test_canonicalize_input_encodes_unicode_as_utf8() -> None:
    assert canonicalize_input({"prompt": "cafe"}) == b'{"prompt":"cafe"}'
    assert canonicalize_input({"prompt": "caf\u00e9"}) == '{"prompt":"café"}'.encode("utf-8")


def test_canonicalize_input_rejects_non_finite_numbers() -> None:
    with pytest.raises(InputNormalizationError):
        canonicalize_input({"value": math.nan})


def test_mock_model_payload_inference_uses_canonical_input() -> None:
    model = DeterministicMockModel()

    first = model.infer_payload({"b": 2, "a": 1})
    second = model.infer_payload({"a": 1, "b": 2})

    assert first == second
