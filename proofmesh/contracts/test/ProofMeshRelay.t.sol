// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ProofMeshRelay} from "../src/ProofMeshRelay.sol";

interface Vm {
    function addr(uint256 privateKey) external returns (address);
    function expectEmit(bool checkTopic1, bool checkTopic2, bool checkTopic3, bool checkData) external;
    function expectRevert(bytes4 revertData) external;
    function expectRevert(bytes calldata revertData) external;
    function prank(address msgSender) external;
    function sign(uint256 privateKey, bytes32 digest) external returns (uint8 v, bytes32 r, bytes32 s);
    function warp(uint256 newTimestamp) external;
}

contract ProofMeshRelayTest {
    Vm private constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address private constant OWNER = address(0xA11CE);
    address private constant ORACLE = address(0xB0B);
    uint256 private constant SIGNER_PRIVATE_KEY = 0xA11CE;
    uint256 private constant UNAUTHORIZED_PRIVATE_KEY = 0xB0B;
    bytes32 private constant EIP712_DOMAIN_TYPEHASH =
        keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)");

    event InferenceRequested(
        bytes32 indexed requestId, address indexed requester, bytes32 inputCommitment, uint256 nonce
    );
    event InferenceVerified(
        bytes32 indexed requestId, bytes32 outputCommitment, bytes32 modelCommitment, address signer
    );
    event AuthorizedSignerUpdated(address indexed previousSigner, address indexed newSigner);

    function testConstructorStoresOwnerSignerAndProtocolMetadata() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        assert(relay.owner() == OWNER);
        assert(relay.authorizedSigner() == ORACLE);
        assert(keccak256(bytes(relay.PROTOCOL_NAME())) == keccak256("ProofMesh"));
        assert(keccak256(bytes(relay.PROTOCOL_VERSION())) == keccak256("1"));
    }

    function testEip712DomainUsesProofMeshNameVersionChainAndContract() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        (
            bytes1 fields,
            string memory name,
            string memory version,
            uint256 chainId,
            address verifyingContract,
            bytes32 salt,
            uint256[] memory extensions
        ) = relay.eip712Domain();

        assert(fields == hex"0f");
        assert(keccak256(bytes(name)) == keccak256("ProofMesh"));
        assert(keccak256(bytes(version)) == keccak256("1"));
        assert(chainId == block.chainid);
        assert(verifyingContract == address(relay));
        assert(salt == bytes32(0));
        assert(extensions.length == 0);
    }

    function testInferenceResponseTypeHashIsCanonical() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        bytes32 expected = keccak256(
            "InferenceResponse(bytes32 requestId,bytes32 outputCommitment,bytes32 modelCommitment,uint256 nonce,uint256 deadline)"
        );

        assert(relay.INFERENCE_RESPONSE_TYPEHASH() == expected);
    }

    function testConstructorRejectsZeroAuthorizedSigner() public {
        try new ProofMeshRelay(OWNER, address(0)) {
            assert(false);
        } catch (bytes memory reason) {
            bytes4 selector;
            assembly {
                selector := mload(add(reason, 0x20))
            }

            assert(selector == ProofMeshRelay.InvalidAuthorizedSigner.selector);
        }
    }

    function testOwnerCanRotateAuthorizedSigner() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        address newSigner = vm.addr(SIGNER_PRIVATE_KEY);

        vm.expectEmit(true, true, false, false);
        emit AuthorizedSignerUpdated(ORACLE, newSigner);

        vm.prank(OWNER);
        relay.updateAuthorizedSigner(newSigner);

        assert(relay.authorizedSigner() == newSigner);
    }

    function testSignerRotationRejectsZeroAddress() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        vm.expectRevert(ProofMeshRelay.InvalidAuthorizedSigner.selector);
        vm.prank(OWNER);
        relay.updateAuthorizedSigner(address(0));
    }

    function testOnlyOwnerCanRotateAuthorizedSigner() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes memory revertData = abi.encodeWithSignature("OwnableUnauthorizedAccount(address)", address(0xBAD));

        vm.expectRevert(revertData);
        vm.prank(address(0xBAD));
        relay.updateAuthorizedSigner(vm.addr(SIGNER_PRIVATE_KEY));
    }

    function testRotatedAuthorizedSignerCanValidateResponses() public {
        address newSigner = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        vm.prank(OWNER);
        relay.updateAuthorizedSigner(newSigner);

        bytes32 requestId = submitDefaultRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = defaultResponse(requestId, block.timestamp + 1);
        bytes memory signature = signResponse(relay, response, SIGNER_PRIVATE_KEY);

        assert(relay.verifyInferenceResponse(requestId, response, signature) == newSigner);
    }

    function testOwnerCanPauseAndUnpause() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        vm.prank(OWNER);
        relay.pause();
        assert(relay.paused());

        vm.prank(OWNER);
        relay.unpause();
        assert(!relay.paused());
    }

    function testOnlyOwnerCanPauseAndUnpause() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes memory revertData = abi.encodeWithSignature("OwnableUnauthorizedAccount(address)", address(0xBAD));

        vm.expectRevert(revertData);
        vm.prank(address(0xBAD));
        relay.pause();

        vm.prank(OWNER);
        relay.pause();

        vm.expectRevert(revertData);
        vm.prank(address(0xBAD));
        relay.unpause();
    }

    function testPauseBlocksInferenceRequestSubmission() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        vm.prank(OWNER);
        relay.pause();

        vm.expectRevert(abi.encodeWithSignature("EnforcedPause()"));
        vm.prank(OWNER);
        relay.submitInferenceRequest(keccak256("input"), 0, block.timestamp + 1);
    }

    function testPauseBlocksResponseVerification() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitDefaultRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = defaultResponse(requestId, block.timestamp + 1);
        bytes memory signature = signResponse(relay, response, SIGNER_PRIVATE_KEY);

        vm.prank(OWNER);
        relay.pause();

        vm.expectRevert(abi.encodeWithSignature("EnforcedPause()"));
        relay.verifyInferenceResponse(requestId, response, signature);
    }

    function testUnpauseRestoresRequestAndResponseFlows() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);

        vm.prank(OWNER);
        relay.pause();
        vm.prank(OWNER);
        relay.unpause();

        bytes32 requestId = submitDefaultRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = defaultResponse(requestId, block.timestamp + 1);
        bytes memory signature = signResponse(relay, response, SIGNER_PRIVATE_KEY);

        relay.verifyInferenceResponse(requestId, response, signature);

        assert(relay.processedResponses(requestId));
    }

    function testInferenceRequestStructCarriesRequestMetadata() public pure {
        ProofMeshRelay.InferenceRequest memory request = ProofMeshRelay.InferenceRequest({
            requestId: bytes32(uint256(1)),
            requester: OWNER,
            inputCommitment: keccak256("input"),
            nonce: 7,
            deadline: 100
        });

        assert(request.requestId == bytes32(uint256(1)));
        assert(request.requester == OWNER);
        assert(request.inputCommitment == keccak256("input"));
        assert(request.nonce == 7);
        assert(request.deadline == 100);
    }

    function testRegisteredRequestsDefaultToFalse() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        assert(!relay.registeredRequests(bytes32(uint256(1))));
    }

    function testProcessedResponsesDefaultToFalse() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        assert(!relay.processedResponses(bytes32(uint256(1))));
    }

    function testRequesterNextNonceDefaultsToZero() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        assert(relay.nextNonce(OWNER) == 0);
    }

    function testGenerateRequestIdMatchesCanonicalEncoding() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        uint256 nonce = 7;

        bytes32 expected = keccak256(abi.encode(OWNER, inputCommitment, nonce, block.chainid, address(relay)));

        assert(relay.generateRequestId(OWNER, inputCommitment, nonce) == expected);
    }

    function testGenerateRequestIdChangesWhenInputsChange() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        ProofMeshRelay otherRelay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        bytes32 baseRequestId = relay.generateRequestId(OWNER, inputCommitment, 7);

        assert(relay.generateRequestId(OWNER, inputCommitment, 7) == baseRequestId);
        assert(relay.generateRequestId(address(0xCAFE), inputCommitment, 7) != baseRequestId);
        assert(relay.generateRequestId(OWNER, keccak256("other-input"), 7) != baseRequestId);
        assert(relay.generateRequestId(OWNER, inputCommitment, 8) != baseRequestId);
        assert(otherRelay.generateRequestId(OWNER, inputCommitment, 7) != baseRequestId);
    }

    function testSubmitInferenceRequestRegistersRequestIncrementsNonceAndEmits() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        uint256 nonce = 0;
        uint256 deadline = block.timestamp + 1;
        bytes32 expectedRequestId = relay.generateRequestId(OWNER, inputCommitment, nonce);

        vm.expectEmit(true, true, false, true);
        emit InferenceRequested(expectedRequestId, OWNER, inputCommitment, nonce);

        vm.prank(OWNER);
        bytes32 requestId = relay.submitInferenceRequest(inputCommitment, nonce, deadline);

        assert(requestId == expectedRequestId);
        assert(relay.registeredRequests(requestId));
        assert(relay.nextNonce(OWNER) == 1);
    }

    function testSubmitInferenceRequestRejectsInvalidNonce() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.InvalidRequestNonce.selector, OWNER, 0, 1));
        vm.prank(OWNER);
        relay.submitInferenceRequest(inputCommitment, 1, block.timestamp + 1);
    }

    function testSubmitInferenceRequestRejectsDuplicateRequestId() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        bytes32 inputCommitment = keccak256("input");
        uint256 deadline = block.timestamp + 1;
        bytes32 requestId = relay.generateRequestId(OWNER, inputCommitment, 0);

        vm.prank(OWNER);
        relay.submitInferenceRequest(inputCommitment, 0, deadline);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.DuplicateRequest.selector, requestId));
        vm.prank(OWNER);
        relay.submitInferenceRequest(inputCommitment, 0, deadline);
    }

    function testSubmitInferenceRequestRejectsExpiredDeadline() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        uint256 currentTimestamp = 100;
        uint256 expiredDeadline = currentTimestamp - 1;
        vm.warp(currentTimestamp);

        vm.expectRevert(
            abi.encodeWithSelector(ProofMeshRelay.ExpiredRequestDeadline.selector, expiredDeadline, currentTimestamp)
        );
        vm.prank(OWNER);
        relay.submitInferenceRequest(keccak256("input"), 0, expiredDeadline);
    }

    function testSubmitInferenceRequestAcceptsDeadlineAtCurrentTimestamp() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        uint256 currentTimestamp = 100;
        vm.warp(currentTimestamp);

        vm.prank(OWNER);
        bytes32 requestId = relay.submitInferenceRequest(keccak256("input"), 0, currentTimestamp);

        assert(relay.registeredRequests(requestId));
    }

    function testSubmitInferenceRequestRejectsZeroInputCommitment() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);

        vm.expectRevert(ProofMeshRelay.InvalidInputCommitment.selector);
        vm.prank(OWNER);
        relay.submitInferenceRequest(bytes32(0), 0, block.timestamp + 1);
    }

    function testInferenceResponseStructCarriesResponseMetadata() public pure {
        ProofMeshRelay.InferenceResponse memory response = ProofMeshRelay.InferenceResponse({
            requestId: bytes32(uint256(1)),
            outputCommitment: keccak256("output"),
            modelCommitment: keccak256("model"),
            nonce: 7,
            deadline: 200
        });

        assert(response.requestId == bytes32(uint256(1)));
        assert(response.outputCommitment == keccak256("output"));
        assert(response.modelCommitment == keccak256("model"));
        assert(response.nonce == 7);
        assert(response.deadline == 200);
    }

    function testInferenceResponseDigestMatchesManualEip712Encoding() public {
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        ProofMeshRelay.InferenceResponse memory response = ProofMeshRelay.InferenceResponse({
            requestId: bytes32(uint256(1)),
            outputCommitment: keccak256("output"),
            modelCommitment: keccak256("model"),
            nonce: 7,
            deadline: 200
        });

        bytes32 expectedStructHash = keccak256(
            abi.encode(
                relay.INFERENCE_RESPONSE_TYPEHASH(),
                response.requestId,
                response.outputCommitment,
                response.modelCommitment,
                response.nonce,
                response.deadline
            )
        );
        bytes32 expectedDomainSeparator = keccak256(
            abi.encode(
                EIP712_DOMAIN_TYPEHASH,
                keccak256(bytes("ProofMesh")),
                keccak256(bytes("1")),
                block.chainid,
                address(relay)
            )
        );
        bytes32 expectedDigest = keccak256(abi.encodePacked("\x19\x01", expectedDomainSeparator, expectedStructHash));

        assert(relay.hashInferenceResponse(response) == expectedStructHash);
        assert(relay.responseDigest(response) == expectedDigest);
    }

    function testRecoverResponseSignerFromEip712Signature() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, ORACLE);
        ProofMeshRelay.InferenceResponse memory response = ProofMeshRelay.InferenceResponse({
            requestId: bytes32(uint256(1)),
            outputCommitment: keccak256("output"),
            modelCommitment: keccak256("model"),
            nonce: 7,
            deadline: 200
        });

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(SIGNER_PRIVATE_KEY, relay.responseDigest(response));
        bytes memory signature = bytes.concat(r, s, bytes1(v));

        assert(relay.recoverResponseSigner(response, signature) == signer);
    }

    function testValidateResponseSignatureAcceptsAuthorizedSigner() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        ProofMeshRelay.InferenceResponse memory response = ProofMeshRelay.InferenceResponse({
            requestId: bytes32(uint256(1)),
            outputCommitment: keccak256("output"),
            modelCommitment: keccak256("model"),
            nonce: 7,
            deadline: 200
        });

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(SIGNER_PRIVATE_KEY, relay.responseDigest(response));
        bytes memory signature = bytes.concat(r, s, bytes1(v));

        assert(relay.validateResponseSignature(response, signature) == signer);
    }

    function testVerifyInferenceResponseAcceptsValidSignedResponse() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitDefaultRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = defaultResponse(requestId, block.timestamp + 1);
        bytes memory signature = signResponse(relay, response, SIGNER_PRIVATE_KEY);

        vm.expectEmit(true, false, false, true);
        emit InferenceVerified(requestId, response.outputCommitment, response.modelCommitment, signer);

        address recoveredSigner = relay.verifyInferenceResponse(requestId, response, signature);

        assert(recoveredSigner == signer);
        assert(relay.processedResponses(requestId));
    }

    function testVerifyInferenceResponseStoresOutputCommitment() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitDefaultRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = defaultResponse(requestId, block.timestamp + 1);
        bytes memory signature = signResponse(relay, response, SIGNER_PRIVATE_KEY);

        relay.verifyInferenceResponse(requestId, response, signature);

        assert(relay.verifiedOutputCommitments(requestId) == response.outputCommitment);
    }

    function testVerifyInferenceResponseStoresModelCommitment() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitDefaultRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = defaultResponse(requestId, block.timestamp + 1);
        bytes memory signature = signResponse(relay, response, SIGNER_PRIVATE_KEY);

        relay.verifyInferenceResponse(requestId, response, signature);

        assert(relay.verifiedModelCommitments(requestId) == response.modelCommitment);
    }

    function testVerifyInferenceResponseRejectsUnknownRequest() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = bytes32(uint256(1));
        ProofMeshRelay.InferenceResponse memory response = defaultResponse(requestId, block.timestamp + 1);
        bytes memory signature = signResponse(relay, response, SIGNER_PRIVATE_KEY);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.UnknownRequest.selector, requestId));
        relay.verifyInferenceResponse(requestId, response, signature);
    }

    function testVerifyInferenceResponseRejectsProcessedResponse() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitDefaultRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = defaultResponse(requestId, block.timestamp + 1);
        bytes memory signature = signResponse(relay, response, SIGNER_PRIVATE_KEY);

        relay.verifyInferenceResponse(requestId, response, signature);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.ProcessedResponse.selector, requestId));
        relay.verifyInferenceResponse(requestId, response, signature);
    }

    function testVerifyInferenceResponseRejectsSignedResponseReplay() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitDefaultRequest(relay);
        ProofMeshRelay.InferenceResponse memory response = defaultResponse(requestId, block.timestamp + 1);
        bytes memory signature = signResponse(relay, response, SIGNER_PRIVATE_KEY);

        relay.verifyInferenceResponse(requestId, response, signature);

        vm.expectRevert(abi.encodeWithSelector(ProofMeshRelay.ProcessedResponse.selector, requestId));
        relay.verifyInferenceResponse(requestId, response, signature);
    }

    function testVerifyInferenceResponseRejectsExpiredResponse() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitDefaultRequest(relay);
        uint256 currentTimestamp = 200;
        uint256 expiredDeadline = currentTimestamp - 1;
        vm.warp(currentTimestamp);
        ProofMeshRelay.InferenceResponse memory response = defaultResponse(requestId, expiredDeadline);
        bytes memory signature = signResponse(relay, response, SIGNER_PRIVATE_KEY);

        vm.expectRevert(
            abi.encodeWithSelector(ProofMeshRelay.ExpiredResponseDeadline.selector, expiredDeadline, currentTimestamp)
        );
        relay.verifyInferenceResponse(requestId, response, signature);
    }

    function testVerifyInferenceResponseAcceptsDeadlineAtCurrentTimestamp() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitDefaultRequest(relay);
        uint256 currentTimestamp = 200;
        vm.warp(currentTimestamp);
        ProofMeshRelay.InferenceResponse memory response = defaultResponse(requestId, currentTimestamp);
        bytes memory signature = signResponse(relay, response, SIGNER_PRIVATE_KEY);

        relay.verifyInferenceResponse(requestId, response, signature);

        assert(relay.processedResponses(requestId));
    }

    function testVerifyInferenceResponseRejectsMismatchedRequestId() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        bytes32 requestId = submitDefaultRequest(relay);
        bytes32 mismatchedRequestId = bytes32(uint256(2));
        ProofMeshRelay.InferenceResponse memory response = defaultResponse(mismatchedRequestId, block.timestamp + 1);
        bytes memory signature = signResponse(relay, response, SIGNER_PRIVATE_KEY);

        vm.expectRevert(
            abi.encodeWithSelector(ProofMeshRelay.ResponseRequestIdMismatch.selector, requestId, mismatchedRequestId)
        );
        relay.verifyInferenceResponse(requestId, response, signature);
    }

    function testValidateResponseSignatureRejectsUnauthorizedSigner() public {
        address signer = vm.addr(SIGNER_PRIVATE_KEY);
        address unauthorizedSigner = vm.addr(UNAUTHORIZED_PRIVATE_KEY);
        ProofMeshRelay relay = new ProofMeshRelay(OWNER, signer);
        ProofMeshRelay.InferenceResponse memory response = ProofMeshRelay.InferenceResponse({
            requestId: bytes32(uint256(1)),
            outputCommitment: keccak256("output"),
            modelCommitment: keccak256("model"),
            nonce: 7,
            deadline: 200
        });

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(UNAUTHORIZED_PRIVATE_KEY, relay.responseDigest(response));
        bytes memory signature = bytes.concat(r, s, bytes1(v));

        try relay.validateResponseSignature(response, signature) {
            assert(false);
        } catch (bytes memory reason) {
            bytes4 selector;
            assembly {
                selector := mload(add(reason, 0x20))
            }

            assert(selector == ProofMeshRelay.UnauthorizedSigner.selector);
            (address recoveredSigner, address expectedSigner) =
                abi.decode(sliceErrorArguments(reason), (address, address));
            assert(recoveredSigner == unauthorizedSigner);
            assert(expectedSigner == signer);
        }
    }

    function sliceErrorArguments(bytes memory reason) private pure returns (bytes memory arguments) {
        arguments = new bytes(reason.length - 4);
        for (uint256 i = 4; i < reason.length; i++) {
            arguments[i - 4] = reason[i];
        }
    }

    function submitDefaultRequest(ProofMeshRelay relay) private returns (bytes32 requestId) {
        vm.prank(OWNER);
        requestId = relay.submitInferenceRequest(keccak256("input"), 0, block.timestamp + 1);
    }

    function defaultResponse(bytes32 requestId, uint256 deadline)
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

    function signResponse(ProofMeshRelay relay, ProofMeshRelay.InferenceResponse memory response, uint256 privateKey)
        private
        returns (bytes memory)
    {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privateKey, relay.responseDigest(response));
        return bytes.concat(r, s, bytes1(v));
    }
}
