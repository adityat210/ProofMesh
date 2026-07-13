// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

contract ProofMeshRelayDeploymentTest {
    address private constant OWNER = address(0xA11CE);
    address private constant ORACLE = address(0xB0B);

    function testDeploymentStoresOwnerAndSigner() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        assert(relay.owner() == OWNER);
        assert(relay.authorizedSigner() == ORACLE);
    }

    function testDeploymentExposesProtocolMetadata() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        assert(keccak256(bytes(relay.PROTOCOL_NAME())) == keccak256("ProofMesh"));
        assert(keccak256(bytes(relay.PROTOCOL_VERSION())) == keccak256("1"));
    }

    function testDeploymentConfiguresEip712Domain() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        (
            bytes1 fields,
            string memory name,
            string memory version,
            uint256 chainId,
            address verifyingContract,
            bytes32 salt,
            uint256[] memory extensions
        ) = relay.eip712Domain();

        assert(fields == hex"0f");
        assert(keccak256(bytes(name)) == keccak256("ProofMesh"));
        assert(keccak256(bytes(version)) == keccak256("1"));
        assert(chainId == block.chainid);
        assert(verifyingContract == address(relay));
        assert(salt == bytes32(0));
        assert(extensions.length == 0);
    }

    function testDeploymentInitialStateIsEmptyAndUnpaused() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 requestId = bytes32(uint256(1));

        assert(!relay.paused());
        assert(!relay.registeredRequests(requestId));
        assert(!relay.processedResponses(requestId));
        assert(relay.verifiedOutputCommitments(requestId) == bytes32(0));
        assert(relay.verifiedModelCommitments(requestId) == bytes32(0));
        assert(relay.nextNonce(OWNER) == 0);
    }
}
