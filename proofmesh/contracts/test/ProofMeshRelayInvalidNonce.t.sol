// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface InvalidNonceVm {
    function expectRevert(bytes calldata revertData) external;
    function prank(address msgSender) external;
}

contract ProofMeshRelayInvalidNonceTest {
    InvalidNonceVm private constant vm = InvalidNonceVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant ORACLE = address(0xB0B);
    address private constant REQUESTER = address(0xCAFE);

    function testFutureRequestNonceReverts() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        uint256 futureNonce = 1;

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.InvalidRequestNonce.selector, REQUESTER, 0, futureNonce));
        vm.prank(REQUESTER);
        relay.submitInferenceRequest(keccak256("input"), futureNonce, block.timestamp + 1);
    }

    function testStaleRequestNonceRevertsAfterSuccessfulSubmission() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        vm.prank(REQUESTER);
        relay.submitInferenceRequest(keccak256("first-input"), 0, block.timestamp + 1);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.InvalidRequestNonce.selector, REQUESTER, 1, 0));
        vm.prank(REQUESTER);
        relay.submitInferenceRequest(keccak256("second-input"), 0, block.timestamp + 1);
    }

    function testInvalidNonceDoesNotAdvanceRequesterNonce() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.InvalidRequestNonce.selector, REQUESTER, 0, 2));
        vm.prank(REQUESTER);
        relay.submitInferenceRequest(keccak256("input"), 2, block.timestamp + 1);

        assert(relay.nextNonce(REQUESTER) == 0);
    }
}
