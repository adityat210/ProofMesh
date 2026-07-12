// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract ProofMeshRelay is Ownable {
    string public constant PROTOCOL_NAME = "ProofMesh";
    string public constant PROTOCOL_VERSION = "1";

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

    address public immutable authorizedSigner;

    error InvalidAuthorizedSigner();

    constructor(address initialOwner, address authorizedSigner_) Ownable(initialOwner) {
        if (authorizedSigner_ == address(0)) {
            revert InvalidAuthorizedSigner();
        }

        authorizedSigner = authorizedSigner_;
    }
}
