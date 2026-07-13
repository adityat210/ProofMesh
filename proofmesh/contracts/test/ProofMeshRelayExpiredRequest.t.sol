// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface ExpiredRequestVm {
    function expectRevert(bytes calldata revertData) external;
    function prank(address msgSender) external;
    function warp(uint256 newTimestamp) external;
}

contract ProofMeshRelayExpiredRequestTest {
    ExpiredRequestVm private constant vm = ExpiredRequestVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant ORACLE = address(0xB0B);
    address private constant REQUESTER = address(0xCAFE);

    function testExpiredRequestSubmissionReverts() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        uint256 currentTimestamp = 200;
        uint256 expiredDeadline = currentTimestamp - 1;
        vm.warp(currentTimestamp);

        vm.expectRevert(
            abi.encodeWithSelector(ProofMeshRelay.ExpiredRequestDeadline.selector, expiredDeadline, currentTimestamp)
        );
        vm.prank(REQUESTER);
        relay.submitInferenceRequest(keccak256("input"), 0, expiredDeadline);
    }

    function testExpiredRequestSubmissionDoesNotRegisterRequestOrAdvanceNonce() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        uint256 currentTimestamp = 200;
        uint256 expiredDeadline = currentTimestamp - 1;
        bytes32 requestId = relay.generateRequestId(REQUESTER, inputCommitment, 0);
        vm.warp(currentTimestamp);

        vm.expectRevert(
            abi.encodeWithSelector(ProofMeshRelay.ExpiredRequestDeadline.selector, expiredDeadline, currentTimestamp)
        );
        vm.prank(REQUESTER);
        relay.submitInferenceRequest(inputCommitment, 0, expiredDeadline);

        assert(!relay.registeredRequests(requestId));
        assert(relay.nextNonce(REQUESTER) == 0);
    }
}
