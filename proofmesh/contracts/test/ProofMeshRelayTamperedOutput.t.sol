// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface TamperedOutputVm {
    function addr(uint256 privateKey) external returns (address);
    function expectRevert(bytes calldata revertData) external;
    function prank(address msgSender) external;
    function sign(uint256 privateKey, bytes32 digest) external returns (uint8 v, bytes32 r, bytes32 s);
}

contract ProofMeshRelayTamperedOutputTest {
    TamperedOutputVm private constant vm = TamperedOutputVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant REQUESTER = address(0xCAFE);
    uint256 private constant SIGNER_PRIVATE_KEY = 0xA11CE;

    function testTamperedOutputCommitmentReverts() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitRequest(relay);
        ProofMeshRelay.InferenceResponse memory signedResponse = responseFor(requestId, keccak256("output"));
        bytes memory signature = signResponse(relay, signedResponse);
        ProofMeshRelay.InferenceResponse memory tamperedResponse = responseFor(requestId, keccak256("tampered-output"));
        address recoveredSigner = relay.recoverResponseSigner(tamperedResponse, signature);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.UnauthorizedSigner.selector, recoveredSigner, signer));
        relay.verifyInferenceResponse(requestId, tamperedResponse, signature);
    }

    function testTamperedOutputCommitmentDoesNotStoreCommitments() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitRequest(relay);
        ProofMeshRelay.InferenceResponse memory signedResponse = responseFor(requestId, keccak256("output"));
        bytes memory signature = signResponse(relay, signedResponse);
        ProofMeshRelay.InferenceResponse memory tamperedResponse = responseFor(requestId, keccak256("tampered-output"));
        address recoveredSigner = relay.recoverResponseSigner(tamperedResponse, signature);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.UnauthorizedSigner.selector, recoveredSigner, signer));
        relay.verifyInferenceResponse(requestId, tamperedResponse, signature);

        assert(!relay.processedResponses(requestId));
        assert(relay.verifiedOutputCommitments(requestId) == bytes32(0));
        assert(relay.verifiedModelCommitments(requestId) == bytes32(0));
    }

    function submitRequest(ProofMeshRelay relay) private returns (bytes32 requestId) {
        vm.prank(REQUESTER);
        requestId = relay.submitInferenceRequest(keccak256("input"), 0, block.timestamp + 1);
    }

    function responseFor(bytes32 requestId, bytes32 outputCommitment)
        private
        view
        returns (ProofMeshRelay.InferenceResponse memory)
    {
        return ProofMeshRelay.InferenceResponse({
            requestId: requestId,
            outputCommitment: outputCommitment,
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
