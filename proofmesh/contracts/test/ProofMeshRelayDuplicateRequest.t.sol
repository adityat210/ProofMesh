// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface DuplicateRequestVm {
    function expectRevert(bytes calldata revertData) external;
    function prank(address msgSender) external;
}

contract ProofMeshRelayDuplicateRequestTest {
    DuplicateRequestVm private constant vm = DuplicateRequestVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant ORACLE = address(0xB0B);
    address private constant REQUESTER = address(0xCAFE);

    function testDuplicateRequestSubmissionRevertsWithRequestId() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        uint256 nonce = 0;
        uint256 deadline = block.timestamp + 1;
        bytes32 requestId = relay.generateRequestId(REQUESTER, inputCommitment, nonce);

        vm.prank(REQUESTER);
        relay.submitInferenceRequest(inputCommitment, nonce, deadline);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.DuplicateRequest.selector, requestId));
        vm.prank(REQUESTER);
        relay.submitInferenceRequest(inputCommitment, nonce, deadline);
    }

    function testDuplicateRequestSubmissionDoesNotClearOriginalRegistration() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        bytes32 requestId = relay.generateRequestId(REQUESTER, inputCommitment, 0);

        vm.prank(REQUESTER);
        relay.submitInferenceRequest(inputCommitment, 0, block.timestamp + 1);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.DuplicateRequest.selector, requestId));
        vm.prank(REQUESTER);
        relay.submitInferenceRequest(inputCommitment, 0, block.timestamp + 1);

        assert(relay.registeredRequests(requestId));
        assert(relay.nextNonce(REQUESTER) == 1);
    }
}
