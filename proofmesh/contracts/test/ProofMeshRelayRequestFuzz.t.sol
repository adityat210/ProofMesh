// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface RequestFuzzVm {
    function assume(bool condition) external;
    function expectRevert(bytes4 revertData) external;
    function prank(address msgSender) external;
}

contract ProofMeshRelayRequestFuzzTest {
    RequestFuzzVm private constant vm = RequestFuzzVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant ORACLE = address(0xB0B);

    function testFuzzRequestIdMatchesCanonicalEncoding(address requester, bytes32 inputCommitment, uint256 nonce)
        public
    {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 expectedRequestId =
            keccak256(abi.encode(requester, inputCommitment, nonce, block.chainid, address(relay)));

        assert(relay.generateRequestId(requester, inputCommitment, nonce) == expectedRequestId);
    }

    function testFuzzValidRequestCommitmentRegistersAndAdvancesNonce(
        address requester,
        bytes32 inputCommitment,
        uint256 seed
    ) public {
        vm.assume(requester != address(0));
        vm.assume(inputCommitment != bytes32(0));
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        uint256 deadline = block.timestamp + (seed % 365 days);
        bytes32 expectedRequestId = relay.generateRequestId(requester, inputCommitment, 0);

        vm.prank(requester);
        bytes32 requestId = relay.submitInferenceRequest(inputCommitment, 0, deadline);

        assert(requestId == expectedRequestId);
        assert(relay.registeredRequests(requestId));
        assert(relay.nextNonce(requester) == 1);
    }

    function testFuzzZeroInputCommitmentReverts(address requester, uint256 nonce, uint256 seed) public {
        vm.assume(requester != address(0));
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        uint256 deadline = block.timestamp + (seed % 365 days);

        vm.expectRevert(ProofMeshRelay.InvalidInputCommitment.selector);
        vm.prank(requester);
        relay.submitInferenceRequest(bytes32(0), nonce, deadline);
    }
}
