pragma solidity ^0.8.0;

import { Script } from "forge-std/Script.sol";
import { console } from "forge-std/console.sol";

import { BaseReceiveable } from "../src/BaseReceiveable.sol";
import { TransferProxy } from "../src/TransferProxy.sol";
import { YOLOTransferLib } from "../src/YOLOTransferLib.sol";

contract TestSend is Script {

    BaseReceiveable br;
    TransferProxy yt;

    function setUp() public {
        vm.deal(msg.sender, 1 ether);

        vm.startBroadcast();

        br = new BaseReceiveable();
        yt = new TransferProxy();
    }

    function run() public {
        console.log("br balance before", address(br).balance);

        /// @dev Option 1: use send
        // payable(br).send(1 ether);

        /// @dev Option 2: use transfer
        // payable(br).transfer(1 ether);

        /// @dev Option 3: use call
        // payable(address(br)).call{value: 1 ether}("");

        /// @dev Option 4: use YOLOTransferLib.yeet
        // Doesn't call receive() or fallback() ✅
        YOLOTransferLib.yeet(address(br), 1 ether);

        console.log("br balance after", address(br).balance);

        vm.stopBroadcast();
    }
}