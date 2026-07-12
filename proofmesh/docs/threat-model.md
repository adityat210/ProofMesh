# ProofMesh Threat Model

This document tracks ProofMesh security assumptions, assets, actors, attack
surfaces, and invariants. It starts as a skeleton and will be expanded as the
contract, service, relay, and adversarial tests are implemented.

## Assets

- Oracle signing key.
- Request IDs and requester nonces.
- Input, output, and model commitments.
- EIP-712 domain parameters: chain ID and verifying contract.
- Verified on-chain inference state.
- Inference service model identity, version, and configuration.

## Actors

- Client submitting inference input.
- TypeScript relay coordinating off-chain and on-chain operations.
- FastAPI inference service producing model outputs.
- Authorized oracle signer.
- Solidity verification contract owner.
- External attacker observing or submitting transactions.
- Malicious or compromised infrastructure provider.

## Trust Assumptions

- The authorized oracle private key is not compromised.
- The relay connects to the intended chain and contract.
- The inference service executes the model represented by the model commitment.
- Canonical serialization is consistent across Solidity, TypeScript, and
  Python.
- Transactions treated as finalized are not later removed by a significant
  chain reorganization.

## Attack Surfaces

- Signature generation, transport, verification, and replay.
- Request nonce assignment and request ID derivation.
- Request and response deadline checks.
- Input and output canonical serialization.
- RPC responses, chain ID configuration, and contract address configuration.
- Inference API request validation and timeout behavior.
- Contract owner controls such as signer rotation and pausing.

## Security Invariants

- Only the authorized oracle signer can authorize a verified response.
- A request ID can be registered at most once.
- A request can receive at most one verified response.
- Expired requests and expired responses are rejected.
- Signatures are bound to the expected chain ID and verifying contract.
- Nonces cannot be reused to replay requests for the same requester.
- Commitments are derived from canonical bytes and cannot be silently changed.

