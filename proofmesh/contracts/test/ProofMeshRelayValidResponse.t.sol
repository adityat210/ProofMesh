// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface ValidResponseVm {
    function addr(uint256 privateKey) external returns (address);
    function expectEmit(bool checkTopic1, bool checkTopic2, bool checkTopic3, bool checkData) external;
    function prank(address msgSender) external;
    function sign(uint256 privateKey, bytes32 digest) external returns (uint8 v, bytes32 r, bytes32 s);
}

contract ProofMeshRelayValidResponseTest {
    ValidResponseVm private constant vm = ValidResponseVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant REQUESTER = address(0xCAFE);
    uint256 private constant SIGNER_PRIVATE_KEY = 0xA11CE;

    event InferenceVerified(
        bytes32 indexed requestId, bytes32 outputCommitment, bytes32 modelCommitment, address signer
    );

    function testValidEip712ResponseVerifiesAndStoresCommitments() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = validResponse(requestId);
        bytes memory signature = signResponse(relay, response);

        vm.expectEmit(true, false, false, true);
        emit InferenceVerified(requestId, response.outputCommitment, response.modelCommitment, signer);

        address recoveredSigner = relay.verifyInferenceResponse(requestId, response, signature);

        assert(recoveredSigner == signer);
        assert(relay.processedResponses(requestId));
        assert(relay.verifiedOutputCommitments(requestId) == response.outputCommitment);
        assert(relay.verifiedModelCommitments(requestId) == response.modelCommitment);
    }

    function testValidEip712ResponseSignatureRecoversAuthorizedSigner() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = validResponse(requestId);
        bytes memory signature = signResponse(relay, response);

        assert(relay.recoverResponseSigner(response, signature) == signer);
        assert(relay.validateResponseSignature(response, signature) == signer);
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
