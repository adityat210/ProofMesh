// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface ReplayedResponseVm {
    function addr(uint256 privateKey) external returns (address);
    function expectRevert(bytes calldata revertData) external;
    function prank(address msgSender) external;
    function sign(uint256 privateKey, bytes32 digest) external returns (uint8 v, bytes32 r, bytes32 s);
}

contract ProofMeshRelayReplayedResponseTest {
    ReplayedResponseVm private constant vm = ReplayedResponseVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant REQUESTER = address(0xCAFE);
    uint256 private constant SIGNER_PRIVATE_KEY = 0xA11CE;

    function testReplayedSignedResponseReverts() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, vm.addr(SIGNER_PRIVATE_KEY));
        bytes32 requestId = submitRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = validResponse(requestId);
        bytes memory signature = signResponse(relay, response);

        relay.verifyInferenceResponse(requestId, response, signature);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.ProcessedResponse.selector, requestId));
        relay.verifyInferenceResponse(requestId, response, signature);
    }

    function testReplayedSignedResponseDoesNotChangeStoredCommitments() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, vm.addr(SIGNER_PRIVATE_KEY));
        bytes32 requestId = submitRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = validResponse(requestId);
        bytes memory signature = signResponse(relay, response);

        relay.verifyInferenceResponse(requestId, response, signature);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.ProcessedResponse.selector, requestId));
        relay.verifyInferenceResponse(requestId, response, signature);

        assert(relay.verifiedOutputCommitments(requestId) == response.outputCommitment);
        assert(relay.verifiedModelCommitments(requestId) == response.modelCommitment);
    }

    function submitRequest(ProofMeshRelay relay) private returns (bytes32 requestId) {
        vm.prank(REQUESTER);
        requestId = relay.submitInferenceRequest(keccak256("input"), 0, block.timestamp + 1);
    }

    function validResponse(bytes32 requestId) private view returns (ProofMeshRelay.InferenceResponse memory) {
        return ProofMeshRelay.InferenceResponse({
            requestId: requestId,
            outputCommitment: keccak256("output"),
            modelCommitment: keccak256("model"),
            nonce: 0,
            deadline: block.timestamp + 1
        });
    }

    function signResponse(ProofMeshRelay relay, ProofMeshRelay.InferenceResponse memory response)
        private
        returns (bytes memory)
    {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(SIGNER_PRIVATE_KEY, relay.responseDigest(response));
        return bytes.concat(r, s, bytes1(v));
    }
}
