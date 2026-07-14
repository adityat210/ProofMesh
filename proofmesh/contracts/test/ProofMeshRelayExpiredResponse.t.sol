// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface ExpiredResponseVm {
    function addr(uint256 privateKey) external returns (address);
    function expectRevert(bytes calldata revertData) external;
    function prank(address msgSender) external;
    function sign(uint256 privateKey, bytes32 digest) external returns (uint8 v, bytes32 r, bytes32 s);
    function warp(uint256 newTimestamp) external;
}

contract ProofMeshRelayExpiredResponseTest {
    ExpiredResponseVm private constant vm = ExpiredResponseVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant REQUESTER = address(0xCAFE);
    uint256 private constant SIGNER_PRIVATE_KEY = 0xA11CE;

    function testExpiredSignedResponseReverts() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, vm.addr(SIGNER_PRIVATE_KEY));
        bytes32 requestId = submitRequest(relay);
        uint256 responseDeadline = block.timestamp + 1;
        ProofMeshRelay.InferenceResponse memory response = validResponse(requestId, responseDeadline);
        bytes memory signature = signResponse(relay, response);

        vm.warp(responseDeadline + 1);

        vm.expectRevert(
            abi.encodeWithSelector(ProofMeshRelay.ExpiredResponseDeadline.selector, responseDeadline, block.timestamp)
        );
        relay.verifyInferenceResponse(requestId, response, signature);
    }

    function testExpiredSignedResponseDoesNotProcessResponse() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, vm.addr(SIGNER_PRIVATE_KEY));
        bytes32 requestId = submitRequest(relay);
        uint256 responseDeadline = block.timestamp + 1;
        ProofMeshRelay.InferenceResponse memory response = validResponse(requestId, responseDeadline);
        bytes memory signature = signResponse(relay, response);

        vm.warp(responseDeadline + 1);

        vm.expectRevert(
            abi.encodeWithSelector(ProofMeshRelay.ExpiredResponseDeadline.selector, responseDeadline, block.timestamp)
        );
        relay.verifyInferenceResponse(requestId, response, signature);

        assert(!relay.processedResponses(requestId));
        assert(relay.verifiedOutputCommitments(requestId) == bytes32(0));
        assert(relay.verifiedModelCommitments(requestId) == bytes32(0));
    }

    function submitRequest(ProofMeshRelay relay) private returns (bytes32 requestId) {
        vm.prank(REQUESTER);
        requestId = relay.submitInferenceRequest(keccak256("input"), 0, block.timestamp + 2);
    }

    function validResponse(bytes32 requestId, uint256 deadline)
        private
        pure
        returns (ProofMeshRelay.InferenceResponse memory)
    {
        return ProofMeshRelay.InferenceResponse({
            requestId: requestId,
            outputCommitment: keccak256("output"),
            modelCommitment: keccak256("model"),
            nonce: 0,
            deadline: deadline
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
