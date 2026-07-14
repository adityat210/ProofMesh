// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface InvariantVm {
    function addr(uint256 privateKey) external returns (address);
    function prank(address msgSender) external;
    function sign(uint256 privateKey, bytes32 digest) external returns (uint8 v, bytes32 r, bytes32 s);
}

contract ProofMeshRelayInvariantTest {
    InvariantVm private constant vm = InvariantVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    ProofMeshRelayInvariantHandler private handler;

    function setUp() public {
        handler = new ProofMeshRelayInvariantHandler(vm);
    }

    function submit(bytes32 inputCommitment, uint256 requesterSeed, uint256 deadlineSeed) public {
        handler.submit(inputCommitment, requesterSeed, deadlineSeed);
    }

    function verify(uint256 requestSeed, bytes32 outputCommitment, bytes32 modelCommitment, uint256 responseNonce)
        public
    {
        handler.verify(requestSeed, outputCommitment, modelCommitment, responseNonce);
    }

    function verifyWithUnauthorizedSigner(
        uint256 requestSeed,
        bytes32 outputCommitment,
        bytes32 modelCommitment,
        uint256 responseNonce
    ) public {
        handler.verifyWithUnauthorizedSigner(requestSeed, outputCommitment, modelCommitment, responseNonce);
    }

    function invariantProcessedResponsesRemainProcessed() public view {
        handler.assertProcessedResponsesRemainProcessed();
    }

    function invariantRequesterNoncesNeverDecrease() public view {
        handler.assertRequesterNoncesNeverDecrease();
    }

    function invariantVerifiedResponsesKeepSingleCommitmentPair() public view {
        handler.assertVerifiedResponsesKeepSingleCommitmentPair();
    }

    function invariantUnauthorizedSignersCannotVerifyOutputs() public view {
        assert(!handler.unauthorizedVerificationSucceeded());
    }
}

contract ProofMeshRelayInvariantHandler {
    InvariantVm private immutable vm;
    ProofMeshRelay public immutable relay;

    address private constant OWNER = address(0xA11CE);
    uint256 private constant SIGNER_PRIVATE_KEY = 0xA11CE;
    uint256 private constant UNAUTHORIZED_PRIVATE_KEY = 0xB0B;

    bytes32[] private requestIds;
    bytes32[] private verifiedRequestIds;
    address[] private requesters;

    mapping(bytes32 requestId => bool trackedRequest) private trackedRequests;
    mapping(bytes32 requestId => bytes32 outputCommitment) private expectedOutputCommitments;
    mapping(bytes32 requestId => bytes32 modelCommitment) private expectedModelCommitments;
    mapping(address requester => uint256 nonce) private highestObservedNonce;

    bool public unauthorizedVerificationSucceeded;

    constructor(InvariantVm vm_) {
        vm = vm_;
        relay = new ProofMeshRelay(OWNER, vm.addr(SIGNER_PRIVATE_KEY));
    }

    function submit(bytes32 inputCommitment, uint256 requesterSeed, uint256 deadlineSeed) public {
        if (inputCommitment == bytes32(0)) {
            return;
        }

        address requester = requesterFor(requesterSeed);
        uint256 nonce = relay.nextNonce(requester);
        uint256 deadline = block.timestamp + 1 + (deadlineSeed % 365 days);

        vm.prank(requester);
        bytes32 requestId = relay.submitInferenceRequest(inputCommitment, nonce, deadline);

        if (!trackedRequests[requestId]) {
            trackedRequests[requestId] = true;
            requestIds.push(requestId);
        }
        requesters.push(requester);
        highestObservedNonce[requester] = nonce + 1;
    }

    function verify(uint256 requestSeed, bytes32 outputCommitment, bytes32 modelCommitment, uint256 responseNonce)
        public
    {
        if (requestIds.length == 0) {
            return;
        }

        bytes32 requestId = requestIds[requestSeed % requestIds.length];
        if (relay.processedResponses(requestId)) {
            return;
        }

        ProofMeshRelay.InferenceResponse memory response = ProofMeshRelay.InferenceResponse({
            requestId: requestId,
            outputCommitment: outputCommitment,
            modelCommitment: modelCommitment,
            nonce: responseNonce,
            deadline: block.timestamp + 1
        });
        bytes memory signature = signResponse(response, SIGNER_PRIVATE_KEY);

        relay.verifyInferenceResponse(requestId, response, signature);

        verifiedRequestIds.push(requestId);
        expectedOutputCommitments[requestId] = outputCommitment;
        expectedModelCommitments[requestId] = modelCommitment;
    }

    function verifyWithUnauthorizedSigner(
        uint256 requestSeed,
        bytes32 outputCommitment,
        bytes32 modelCommitment,
        uint256 responseNonce
    ) public {
        if (requestIds.length == 0) {
            return;
        }

        bytes32 requestId = requestIds[requestSeed % requestIds.length];
        if (relay.processedResponses(requestId)) {
            return;
        }

        ProofMeshRelay.InferenceResponse memory response = ProofMeshRelay.InferenceResponse({
            requestId: requestId,
            outputCommitment: outputCommitment,
            modelCommitment: modelCommitment,
            nonce: responseNonce,
            deadline: block.timestamp + 1
        });
        bytes memory signature = signResponse(response, UNAUTHORIZED_PRIVATE_KEY);

        try relay.verifyInferenceResponse(requestId, response, signature) {
            unauthorizedVerificationSucceeded = true;
        } catch {}
    }

    function assertProcessedResponsesRemainProcessed() public view {
        for (uint256 i = 0; i < verifiedRequestIds.length; i++) {
            assert(relay.processedResponses(verifiedRequestIds[i]));
        }
    }

    function assertRequesterNoncesNeverDecrease() public view {
        for (uint256 i = 0; i < requesters.length; i++) {
            address requester = requesters[i];
            assert(relay.nextNonce(requester) >= highestObservedNonce[requester]);
        }
    }

    function assertVerifiedResponsesKeepSingleCommitmentPair() public view {
        for (uint256 i = 0; i < verifiedRequestIds.length; i++) {
            bytes32 requestId = verifiedRequestIds[i];
            assert(relay.verifiedOutputCommitments(requestId) == expectedOutputCommitments[requestId]);
            assert(relay.verifiedModelCommitments(requestId) == expectedModelCommitments[requestId]);
        }
    }

    function requesterFor(uint256 seed) private pure returns (address requester) {
        requester = address(uint160(uint256(keccak256(abi.encode("requester", seed)))));
        if (requester == address(0)) {
            requester = address(1);
        }
    }

    function signResponse(ProofMeshRelay.InferenceResponse memory response, uint256 privateKey)
        private
        returns (bytes memory)
    {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privateKey, relay.responseDigest(response));
        return bytes.concat(r, s, bytes1(v));
    }
}
