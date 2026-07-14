from proofmesh_inference.commitments import generate_output_commitment, keccak256_hex
from proofmesh_inference.normalization import canonicalize_input


def test_keccak256_hex_matches_ethereum_empty_string_vector() -> None:
    assert keccak256_hex(b"") == "0xc5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470"


def test_keccak256_hex_matches_ethereum_hello_vector() -> None:
    assert keccak256_hex(b"hello") == "0x1c8aff950685c2ed4bc3174f3472287b56d9517b9c948127319a09a7a36deac8"


def test_output_commitment_uses_canonical_output_bytes() -> None:
    first_output = {"text": "ok", "tokens": [2, 1]}
    second_output = {"tokens": [2, 1], "text": "ok"}

    assert generate_output_commitment(first_output) == generate_output_commitment(second_output)
    assert generate_output_commitment(first_output) == keccak256_hex(canonicalize_input(first_output))


def test_output_commitment_changes_when_output_changes() -> None:
    assert generate_output_commitment({"text": "ok"}) != generate_output_commitment({"text": "changed"})
