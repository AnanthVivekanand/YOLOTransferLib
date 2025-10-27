// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import { Script } from "forge-std/Script.sol";
import { DeployTransferProxyLibrary } from "../src/DeployTransferProxyLibrary.sol";

contract DeployTransferProxy is Script {
    function run() public {
        vm.startBroadcast();
        DeployTransferProxyLibrary.deployTransferProxy();
        vm.stopBroadcast();
    }
}