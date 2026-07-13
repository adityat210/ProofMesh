// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {EIP712} from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";

contract ProofMeshRelay is Ownable, Pausable, EIP712 {
    string public constant PROTOCOL_NAME = "ProofMesh";
    string public constant PROTOCOL_VERSION = "1";
    bytes32 public constant INFERENCE_RESPONSE_TYPEHASH = keccak256(
        "InferenceResponse(bytes32 requestId,bytes32 outputCommitment,bytes32 modelCommitment,uint256 nonce,uint256 deadline)"
    );

    struct InferenceRequest {
        bytes32 requestId;
        address requester;
        bytes32 inputCommitment;
        uint256 nonce;
        uint256 deadline;
    }

    struct InferenceResponse {
        bytes32 requestId;
        bytes32 outputCommitment;
        bytes32 modelCommitment;
        uint256 nonce;
        uint256 deadline;
    }

    address public authorizedSigner;
    mapping(bytes32 requestId => bool registered) public registeredRequests;
    mapping(bytes32 requestId => bool processed) public processedResponses;
    mapping(bytes32 requestId => bytes32 outputCommitment) public verifiedOutputCommitments;
    mapping(bytes32 requestId => bytes32 modelCommitment) public verifiedModelCommitments;
    mapping(address requester => uint256 nonce) public nextNonce;

    event InferenceRequested(
        bytes32 indexed requestId, address indexed requester, bytes32 inputCommitment, uint256 nonce
    );
    event InferenceVerified(
        bytes32 indexed requestId, bytes32 outputCommitment, bytes32 modelCommitment, address signer
    );
    event AuthorizedSignerUpdated(address indexed previousSigner, address indexed newSigner);

    error InvalidAuthorizedSigner();
    error DuplicateRequest(bytes32 requestId);
    error ExpiredRequestDeadline(uint256 deadline, uint256 currentTimestamp);
    error ExpiredResponseDeadline(uint256 deadline, uint256 currentTimestamp);
    error InvalidInputCommitment();
    error InvalidRequestNonce(address requester, uint256 expectedNonce, uint256 actualNonce);
    error ProcessedResponse(bytes32 requestId);
    error ResponseRequestIdMismatch(bytes32 expectedRequestId, bytes32 actualRequestId);
    error UnauthorizedSigner(address recoveredSigner, address authorizedSigner);
    error UnknownRequest(bytes32 requestId);

    constructor(address initialOwner, address authorizedSigner_)
        Ownable(initialOwner)
        EIP712(PROTOCOL_NAME, PROTOCOL_VERSION)
    {
        if (authorizedSigner_ == address(0)) {
            revert InvalidAuthorizedSigner();
        }

        authorizedSigner = authorizedSigner_;
    }

    function updateAuthorizedSigner(address newAuthorizedSigner) external onlyOwner {
        if (newAuthorizedSigner == address(0)) {
            revert InvalidAuthorizedSigner();
        }

        address previousSigner = authorizedSigner;
        authorizedSigner = newAuthorizedSigner;

        emit AuthorizedSignerUpdated(previousSigner, newAuthorizedSigner);
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    function hashInferenceResponse(InferenceResponse memory response) public pure returns (bytes32) {
        return keccak256(
            abi.encode(
                INFERENCE_RESPONSE_TYPEHASH,
                response.requestId,
                response.outputCommitment,
                response.modelCommitment,
                response.nonce,
                response.deadline
            )
        );
    }

    function generateRequestId(address requester, bytes32 inputCommitment, uint256 nonce)
        public
        view
        returns (bytes32)
    {
        return keccak256(abi.encode(requester, inputCommitment, nonce, block.chainid, address(this)));
    }

    function submitInferenceRequest(bytes32 inputCommitment, uint256 nonce, uint256 deadline)
        external
        whenNotPaused
        returns (bytes32 requestId)
    {
        if (inputCommitment == bytes32(0)) {
            revert InvalidInputCommitment();
        }
        if (deadline < block.timestamp) {
            revert ExpiredRequestDeadline(deadline, block.timestamp);
        }

        requestId = generateRequestId(msg.sender, inputCommitment, nonce);
        if (registeredRequests[requestId]) {
            revert DuplicateRequest(requestId);
        }

        uint256 expectedNonce = nextNonce[msg.sender];
        if (nonce != expectedNonce) {
            revert InvalidRequestNonce(msg.sender, expectedNonce, nonce);
        }

        registeredRequests[requestId] = true;
        nextNonce[msg.sender] = expectedNonce + 1;

        emit InferenceRequested(requestId, msg.sender, inputCommitment, nonce);
    }

    function responseDigest(InferenceResponse memory response) public view returns (bytes32) {
        return _hashTypedDataV4(hashInferenceResponse(response));
    }

    function verifyInferenceResponse(bytes32 requestId, InferenceResponse memory response, bytes memory signature)
        public
        whenNotPaused
        returns (address signer)
    {
        if (response.requestId != requestId) {
            revert ResponseRequestIdMismatch(requestId, response.requestId);
        }
        if (!registeredRequests[requestId]) {
            revert UnknownRequest(requestId);
        }
        if (processedResponses[requestId]) {
            revert ProcessedResponse(requestId);
        }
        if (response.deadline < block.timestamp) {
            revert ExpiredResponseDeadline(response.deadline, block.timestamp);
        }

        signer = validateResponseSignature(response, signature);
        processedResponses[requestId] = true;
        verifiedOutputCommitments[requestId] = response.outputCommitment;
        verifiedModelCommitments[requestId] = response.modelCommitment;

        emit InferenceVerified(requestId, response.outputCommitment, response.modelCommitment, signer);
    }

    function recoverResponseSigner(InferenceResponse memory response, bytes memory signature)
        public
        view
        returns (address)
    {
        return ECDSA.recover(responseDigest(response), signature);
    }

    function validateResponseSignature(InferenceResponse memory response, bytes memory signature)
        public
        view
        returns (address)
    {
        address recoveredSigner = recoverResponseSigner(response, signature);
        if (recoveredSigner != authorizedSigner) {
            revert UnauthorizedSigner(recoveredSigner, authorizedSigner);
        }

        return recoveredSigner;
    }
}
