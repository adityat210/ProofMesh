// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

contract ProofMeshRelayRequestIdTest {
    address private constant OWNER = address(0xA11CE);
    address private constant ORACLE = address(0xB0B);

    function testRequestIdIsDeterministicForIdenticalInputs() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        uint256 nonce = 7;

        bytes32 firstRequestId = relay.generateRequestId(OWNER, inputCommitment, nonce);
        bytes32 secondRequestId = relay.generateRequestId(OWNER, inputCommitment, nonce);

        assert(firstRequestId == secondRequestId);
    }

    function testRequestIdMatchesCanonicalEncoding() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        uint256 nonce = 7;
        bytes32 expectedRequestId = keccak256(abi.encode(OWNER, inputCommitment, nonce, block.chainid, address(relay)));

        assert(relay.generateRequestId(OWNER, inputCommitment, nonce) == expectedRequestId);
    }

    function testRequestIdChangesWhenRequesterChanges() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        bytes32 requestId = relay.generateRequestId(OWNER, inputCommitment, 7);

        assert(relay.generateRequestId(address(0xCAFE), inputCommitment, 7) != requestId);
    }

    function testRequestIdChangesWhenInputCommitmentChanges() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 requestId = relay.generateRequestId(OWNER, keccak256("input"), 7);

        assert(relay.generateRequestId(OWNER, keccak256("other-input"), 7) != requestId);
    }

    function testRequestIdChangesWhenNonceChanges() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        bytes32 requestId = relay.generateRequestId(OWNER, inputCommitment, 7);

        assert(relay.generateRequestId(OWNER, inputCommitment, 8) != requestId);
    }

    function testRequestIdChangesWhenVerifyingContractChanges() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        ProofMeshRelay otherRelay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        uint256 nonce = 7;

        assert(
            otherRelay.generateRequestId(OWNER, inputCommitment, nonce)
                != relay.generateRequestId(OWNER, inputCommitment, nonce)
        );
    }
}
