// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import { TransferProxy } from "./TransferProxy.sol";

library DeployTransferProxyLibrary {
    function deployTransferProxy() internal returns (address) {
        return address(new TransferProxy{salt: bytes32(uint256(11646))}());
    }
}