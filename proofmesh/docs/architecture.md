# ProofMesh Architecture

ProofMesh is a verifiable inference system that binds an off-chain model result
to an on-chain commitment verified by a Solidity contract.

## System Flow

```mermaid
flowchart LR
  Client[Client] --> Relay[TypeScript relay]
  Relay --> Service[FastAPI inference service]
  Service --> SignedResponse[Signed response]
  SignedResponse --> Relay
  Relay --> Contract[Solidity verification contract]
```

## Components

### Client

The client provides inference input and receives commitments, transaction
hashes, and the verified response metadata returned by the relay.

### TypeScript Relay

The relay coordinates the request lifecycle. It computes request commitments,
submits requests on chain, sends the request to the inference service, verifies
the oracle signature off chain, and submits signed responses to the contract.

### FastAPI Inference Service

The inference service executes the declared model, canonicalizes outputs,
computes commitments, and signs the EIP-712 response payload with the authorized
oracle key.

### Solidity Verification Contract

The contract validates typed structured data signatures, enforces replay
protection and deadlines, records request state, and stores or emits verified
commitments.

## Trust Boundaries

The client does not directly trust the inference service response; the relay and
contract verify the response signature and commitments. The relay is an
untrusted coordinator for on-chain security, because the contract rechecks
signature authorization, request registration, replay protection, and deadlines.
The oracle private key is trusted to represent the declared inference service.
The blockchain is trusted to execute contract logic and preserve finalized
state.

## Responsibilities

- The client is responsible for supplying input and validating returned metadata.
- The relay is responsible for orchestration, off-chain prevalidation, and
  transaction submission.
- The inference service is responsible for deterministic serialization,
  inference execution, commitment generation, and response signing.
- The contract is responsible for final authorization, replay protection,
  deadline enforcement, and commitment persistence or emission.

