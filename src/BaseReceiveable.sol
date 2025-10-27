// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract BaseReceiveable {

    uint256 balance = 0;
    uint256[] data = new uint256[](10);

    fallback() external payable {
        /// @dev Waste hella gas
        balance += msg.value;

        for (uint256 i = 0; i < 10; i++) {
            data[i] = i;
        }
    }
}