// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface UnauthorizedSignerVm {
    function addr(uint256 privateKey) external returns (address);
    function expectRevert(bytes calldata revertData) external;
    function prank(address msgSender) external;
    function sign(uint256 privateKey, bytes32 digest) external returns (uint8 v, bytes32 r, bytes32 s);
}

contract ProofMeshRelayUnauthorizedSignerTest {
    UnauthorizedSignerVm private constant vm =
        UnauthorizedSignerVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant REQUESTER = address(0xCAFE);
    uint256 private constant SIGNER_PRIVATE_KEY = 0xA11CE;
    uint256 private constant UNAUTHORIZED_PRIVATE_KEY = 0xB0B;

    function testUnauthorizedResponseSignerReverts() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        address unauthorizedSigner = vm.addr(UNAUTHORIZED_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = validResponse(requestId);
        bytes memory signature = signResponse(relay, response, UNAUTHORIZED_PRIVATE_KEY);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.UnauthorizedSigner.selector, unauthorizedSigner, signer));
        relay.verifyInferenceResponse(requestId, response, signature);
    }

    function testUnauthorizedResponseSignerDoesNotProcessResponse() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        address unauthorizedSigner = vm.addr(UNAUTHORIZED_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = validResponse(requestId);
        bytes memory signature = signResponse(relay, response, UNAUTHORIZED_PRIVATE_KEY);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.UnauthorizedSigner.selector, unauthorizedSigner, signer));
        relay.verifyInferenceResponse(requestId, response, signature);

        assert(!relay.processedResponses(requestId));
        assert(relay.verifiedOutputCommitments(requestId) == bytes32(0));
        assert(relay.verifiedModelCommitments(requestId) == bytes32(0));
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

    function signResponse(ProofMeshRelay relay, ProofMeshRelay.InferenceResponse memory response, uint256 privateKey)
        private
        returns (bytes memory)
    {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privateKey, relay.responseDigest(response));
        return bytes.concat(r, s, bytes1(v));
    }
}
