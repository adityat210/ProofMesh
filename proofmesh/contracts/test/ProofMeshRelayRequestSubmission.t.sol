// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface RequestSubmissionVm {
    function expectEmit(bool checkTopic1, bool checkTopic2, bool checkTopic3, bool checkData) external;
    function prank(address msgSender) external;
}

contract ProofMeshRelayRequestSubmissionTest {
    RequestSubmissionVm private constant vm =
        RequestSubmissionVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant ORACLE = address(0xB0B);
    address private constant REQUESTER = address(0xCAFE);
    address private constant OTHER_REQUESTER = address(0xBEEF);

    event InferenceRequested(
        bytes32 indexed requestId, address indexed requester, bytes32 inputCommitment, uint256 nonce
    );

    function testSuccessfulRequestSubmissionReturnsDeterministicRequestId() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        uint256 nonce = 0;
        uint256 deadline = block.timestamp + 1;
        bytes32 expectedRequestId = relay.generateRequestId(REQUESTER, inputCommitment, nonce);

        vm.prank(REQUESTER);
        bytes32 requestId = relay.submitInferenceRequest(inputCommitment, nonce, deadline);

        assert(requestId == expectedRequestId);
    }

    function testSuccessfulRequestSubmissionRegistersRequestAndIncrementsNonce() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");

        vm.prank(REQUESTER);
        bytes32 requestId = relay.submitInferenceRequest(inputCommitment, 0, block.timestamp + 1);

        assert(relay.registeredRequests(requestId));
        assert(relay.nextNonce(REQUESTER) == 1);
    }

    function testSuccessfulRequestSubmissionEmitsRequestEvent() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        uint256 nonce = 0;
        bytes32 expectedRequestId = relay.generateRequestId(REQUESTER, inputCommitment, nonce);

        vm.expectEmit(true, true, false, true);
        emit InferenceRequested(expectedRequestId, REQUESTER, inputCommitment, nonce);

        vm.prank(REQUESTER);
        relay.submitInferenceRequest(inputCommitment, nonce, block.timestamp + 1);
    }

    function testSuccessfulRequestSubmissionTracksRequesterNoncesIndependently() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        vm.prank(REQUESTER);
        relay.submitInferenceRequest(keccak256("requester-input"), 0, block.timestamp + 1);

        vm.prank(OTHER_REQUESTER);
        relay.submitInferenceRequest(keccak256("other-requester-input"), 0, block.timestamp + 1);

        assert(relay.nextNonce(REQUESTER) == 1);
        assert(relay.nextNonce(OTHER_REQUESTER) == 1);
    }
}
