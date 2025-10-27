// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract TransferProxy {
    fallback() external payable {
        assembly {
            selfdestruct(calldataload(0))
        }
    }
}