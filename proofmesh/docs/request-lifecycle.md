# Verifiable Inference Request Lifecycle

ProofMesh treats each inference as a request-response pair bound by stable
commitments, deadlines, nonces, and an EIP-712 oracle signature.

## Lifecycle

1. The client creates an inference request with an input payload and deadline.
2. The relay canonicalizes the input and computes the input commitment.
3. The relay reads or assigns the requester nonce used for replay protection.
4. The relay derives the request ID from the requester, input commitment, nonce,
   chain ID, and verifying contract address.
5. The relay submits the inference request to the Solidity contract.
6. The contract rejects expired, duplicate, malformed, or replayed requests.
7. The relay sends the registered request to the FastAPI inference service.
8. The service validates the request metadata and executes the declared model.
9. The service canonicalizes the model output and computes the output
   commitment.
10. The service computes the model commitment for the model identity, version,
    and configuration used for the run.
11. The oracle signs the EIP-712 inference response payload containing the
    request ID, output commitment, model commitment, nonce, and deadline.
12. The relay verifies the oracle signature off chain against the expected
    chain ID, verifying contract, and authorized signer.
13. The relay submits the signed response to the Solidity contract.
14. The contract reconstructs the EIP-712 digest and recovers the signer.
15. The contract rejects unauthorized signers, expired responses, unknown
    request IDs, mismatched request IDs, duplicate responses, and replayed
    signatures.
16. The contract stores or emits the verified output and model commitments.
17. The client receives the commitments and transaction metadata from the relay.

## Replay and Duplicate Rejection

Request IDs are unique for a requester, input commitment, nonce, chain ID, and
contract address. A registered request ID cannot be registered again. A verified
response for a request ID cannot be processed again, even if the original signed
payload is resubmitted.

## Deadline Enforcement

Requests and responses carry deadlines. The relay and inference service
prevalidate deadlines to avoid unnecessary work, and the contract enforces them
as the final authority for on-chain acceptance.

