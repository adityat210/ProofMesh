import json
from typing import Any


class InputNormalizationError(ValueError):
    """Raised when an inference input cannot be canonically serialized."""


def canonicalize_input(value: Any) -> bytes:
    try:
        canonical_json = json.dumps(
            value,
            allow_nan=False,
            ensure_ascii=False,
            separators=(",", ":"),
            sort_keys=True,
        )
    except (TypeError, ValueError) as exc:
        raise InputNormalizationError("input must be finite JSON-serializable data") from exc

    return canonical_json.encode("utf-8")
