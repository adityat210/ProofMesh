// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface ResponseFuzzVm {
    function addr(uint256 privateKey) external returns (address);
    function assume(bool condition) external;
    function expectRevert(bytes calldata revertData) external;
    function prank(address msgSender) external;
    function sign(uint256 privateKey, bytes32 digest) external returns (uint8 v, bytes32 r, bytes32 s);
}

contract ProofMeshRelayResponseFuzzTest {
    ResponseFuzzVm private constant vm = ResponseFuzzVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant REQUESTER = address(0xCAFE);
    uint256 private constant SIGNER_PRIVATE_KEY = 0xA11CE;

    function testFuzzOutputMutationInvalidatesSignature(
        bytes32 signedOutput,
        bytes32 tamperedOutput,
        bytes32 modelCommitment,
        uint256 nonce,
        uint256 seed
    ) public {
        vm.assume(tamperedOutput != signedOutput);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, vm.addr(SIGNER_PRIVATE_KEY));
        bytes32 requestId = submitRequest(relay);
        uint256 deadline = block.timestamp + 1 + (seed % 365 days);
        ProofMeshRelay.InferenceResponse memory signedResponse =
            responseFor(requestId, signedOutput, modelCommitment, nonce, deadline);
        bytes memory signature = signResponse(relay, signedResponse);
        ProofMeshRelay.InferenceResponse memory tamperedResponse =
            responseFor(requestId, tamperedOutput, modelCommitment, nonce, deadline);

        expectUnauthorizedSigner(relay, tamperedResponse, signature);
        relay.verifyInferenceResponse(requestId, tamperedResponse, signature);
    }

    function testFuzzModelMutationInvalidatesSignature(
        bytes32 outputCommitment,
        bytes32 signedModel,
        bytes32 tamperedModel,
        uint256 nonce,
        uint256 seed
    ) public {
        vm.assume(tamperedModel != signedModel);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, vm.addr(SIGNER_PRIVATE_KEY));
        bytes32 requestId = submitRequest(relay);
        uint256 deadline = block.timestamp + 1 + (seed % 365 days);
        ProofMeshRelay.InferenceResponse memory signedResponse =
            responseFor(requestId, outputCommitment, signedModel, nonce, deadline);
        bytes memory signature = signResponse(relay, signedResponse);
        ProofMeshRelay.InferenceResponse memory tamperedResponse =
            responseFor(requestId, outputCommitment, tamperedModel, nonce, deadline);

        expectUnauthorizedSigner(relay, tamperedResponse, signature);
        relay.verifyInferenceResponse(requestId, tamperedResponse, signature);
    }

    function testFuzzNonceMutationInvalidatesSignature(
        bytes32 outputCommitment,
        bytes32 modelCommitment,
        uint256 signedNonce,
        uint256 tamperedNonce,
        uint256 seed
    ) public {
        vm.assume(tamperedNonce != signedNonce);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, vm.addr(SIGNER_PRIVATE_KEY));
        bytes32 requestId = submitRequest(relay);
        uint256 deadline = block.timestamp + 1 + (seed % 365 days);
        ProofMeshRelay.InferenceResponse memory signedResponse =
            responseFor(requestId, outputCommitment, modelCommitment, signedNonce, deadline);
        bytes memory signature = signResponse(relay, signedResponse);
        ProofMeshRelay.InferenceResponse memory tamperedResponse =
            responseFor(requestId, outputCommitment, modelCommitment, tamperedNonce, deadline);

        expectUnauthorizedSigner(relay, tamperedResponse, signature);
        relay.verifyInferenceResponse(requestId, tamperedResponse, signature);
    }

    function expectUnauthorizedSigner(
        ProofMeshRelay relay,
        ProofMeshRelay.InferenceResponse memory response,
        bytes memory signature
    ) private {
        address recoveredSigner = relay.recoverResponseSigner(response, signature);
        vm.expectRevert(
            abi.encodeWithSelector(
                ProofMeshRelay.UnauthorizedSigner.selector, recoveredSigner, relay.authorizedSigner()
            )
        );
    }

    function submitRequest(ProofMeshRelay relay) private returns (bytes32 requestId) {
        vm.prank(REQUESTER);
        requestId = relay.submitInferenceRequest(keccak256("input"), 0, block.timestamp + 1);
    }

    function responseFor(
        bytes32 requestId,
        bytes32 outputCommitment,
        bytes32 modelCommitment,
        uint256 nonce,
        uint256 deadline
    ) private pure returns (ProofMeshRelay.InferenceResponse memory) {
        return ProofMeshRelay.InferenceResponse({
            requestId: requestId,
            outputCommitment: outputCommitment,
            modelCommitment: modelCommitment,
            nonce: nonce,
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
