// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

contract ProofMeshRelayTest {
    address private constant OWNER = address(0xA11CE);
    address private constant ORACLE = address(0xB0B);

    function testConstructorStoresOwnerSignerAndProtocolMetadata() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        assert(relay.owner() == OWNER);
        assert(relay.authorizedSigner() == ORACLE);
        assert(keccak256(bytes(relay.PROTOCOL_NAME())) == keccak256("ProofMesh"));
        assert(keccak256(bytes(relay.PROTOCOL_VERSION())) == keccak256("1"));
    }

    function testConstructorRejectsZeroAuthorizedSigner() public {
        try new ProofMeshRelay(OWNER, address(0)) {
            assert(false);
        } catch (bytes memory reason) {
            bytes4 selector;
            assembly {
                selector := mload(add(reason, 0x20))
            }

            assert(selector == ProofMeshRelay.InvalidAuthorizedSigner.selector);
        }
    }
}
