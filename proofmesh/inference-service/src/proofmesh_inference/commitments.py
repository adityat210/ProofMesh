from typing import Any

from Crypto.Hash import keccak

from proofmesh_inference.normalization import canonicalize_input


def keccak256_hex(data: bytes) -> str:
    digest = keccak.new(digest_bits=256)
    digest.update(data)
    return "0x" + digest.hexdigest()


def generate_output_commitment(output: Any) -> str:
    return keccak256_hex(canonicalize_input(output))
