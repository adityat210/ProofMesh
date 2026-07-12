// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {EIP712} from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";

contract OpenZeppelinImportHarness is EIP712, Ownable, Pausable {
    constructor() EIP712("ProofMesh", "1") Ownable(msg.sender) {}

    function recover(bytes32 digest, bytes memory signature) public pure returns (address) {
        return ECDSA.recover(digest, signature);
    }
}

contract OpenZeppelinImportsTest {
    function testOpenZeppelinContractsAreAvailable() public {
        OpenZeppelinImportHarness harness = new OpenZeppelinImportHarness();

        assert(harness.owner() == address(this));
        assert(!harness.paused());
    }
}
