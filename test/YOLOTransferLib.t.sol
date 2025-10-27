// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import { Test } from "forge-std/Test.sol";
import { console } from "forge-std/console.sol";

import { YOLOTransferLib } from "../src/YOLOTransferLib.sol";
import { TransferProxy } from "../src/TransferProxy.sol";
import { BaseReceiveable } from "../src/BaseReceiveable.sol";
import { DeployTransferProxyLibrary } from "../src/DeployTransferProxyLibrary.sol";

contract RevertingReceiver {
    fallback() external payable {
        revert("I don't accept ETH");
    }
}

contract NoFallbackReceiver {
    // Contract with no fallback or receive function
}

contract GasGuzzler {
    fallback() external payable {
        // Consume a lot of gas to test gas handling
        for (uint256 i = 0; i < 1000; i++) {
            uint256 x = i * 2;
            x = x + 1;
        }
    }
}

contract YOLOTransferLibTest is Test {
    using YOLOTransferLib for address;

    TransferProxy public proxy;
    BaseReceiveable public baseReceiveable;
    RevertingReceiver public revertingReceiver;
    NoFallbackReceiver public noFallbackReceiver;
    GasGuzzler public gasGuzzler;

    address public recipient;
    address public constant PROXY_ADDRESS = 0xC0DeCA4a96FB10A5b62C6D5Ed5D97C2f9e000c46;

    function setUp() public {
        recipient = makeAddr("recipient");
        baseReceiveable = new BaseReceiveable();
        revertingReceiver = new RevertingReceiver();
        noFallbackReceiver = new NoFallbackReceiver();
        gasGuzzler = new GasGuzzler();

        // Fund the test contract
        vm.deal(address(this), 100 ether);

        // Deploy proxy once for all tests (except test_RevertWhenProxyNotDeployed)
        deployProxy();
    }

    function deployProxy() internal {
        // Deploy TransferProxy using the deployment library
        address expectedAddress = 0xC0DeCA4a96FB10A5b62C6D5Ed5D97C2f9e000c46;

        address deployedAddress = DeployTransferProxyLibrary.deployTransferProxy();
        require(deployedAddress == expectedAddress, "Unexpected deployment address");

        proxy = TransferProxy(payable(expectedAddress));

        // Verify the address starts with C0DE
        require(
            uint160(expectedAddress) >> 144 == 0xC0DE,
            "Proxy address must start with C0DE"
        );
    }

    function test_ProxyAddressStartsWithC0DE() public {
        address proxyAddr = address(proxy);

        // Extract the first 2 bytes (4 hex characters) of the address
        bytes20 addrBytes = bytes20(proxyAddr);
        bytes2 prefix = bytes2(addrBytes);

        // Check that the prefix is 0xC0DE
        assertEq(prefix, bytes2(0xC0DE), "Proxy address should start with C0DE");

        console.log("Deployed proxy address:", proxyAddr);
        console.logBytes2(prefix);
    }

    function test_YeetToEOA() public {
        uint256 amount = 1 ether;
        uint256 balanceBefore = recipient.balance;

        YOLOTransferLib.yeet(recipient, amount);

        assertEq(recipient.balance, balanceBefore + amount, "Recipient should receive funds");
    }

    function test_YeetToContractWithFallback() public {
        uint256 amount = 0.5 ether;
        uint256 balanceBefore = address(baseReceiveable).balance;

        YOLOTransferLib.yeet(address(baseReceiveable), amount);

        assertEq(
            address(baseReceiveable).balance,
            balanceBefore + amount,
            "Contract should receive funds via selfdestruct"
        );
    }

    function test_YeetToRevertingContract() public {
        uint256 amount = 0.25 ether;
        uint256 balanceBefore = address(revertingReceiver).balance;

        // Should succeed even though contract reverts on receive
        YOLOTransferLib.yeet(address(revertingReceiver), amount);

        assertEq(
            address(revertingReceiver).balance,
            balanceBefore + amount,
            "Reverting contract should still receive funds via selfdestruct"
        );
    }

    function test_YeetToNoFallbackContract() public {
        uint256 amount = 0.1 ether;
        uint256 balanceBefore = address(noFallbackReceiver).balance;

        // Should succeed even without fallback
        YOLOTransferLib.yeet(address(noFallbackReceiver), amount);

        assertEq(
            address(noFallbackReceiver).balance,
            balanceBefore + amount,
            "Contract without fallback should receive funds via selfdestruct"
        );
    }

    function test_YeetZeroAmount() public {
        uint256 balanceBefore = recipient.balance;

        YOLOTransferLib.yeet(recipient, 0);

        assertEq(recipient.balance, balanceBefore, "Zero transfer should not change balance");
    }

    function test_YeetInsufficientBalance() public {
        // Try to send more than we have
        uint256 amount = address(this).balance + 1 ether;

        // Capture the balance before
        uint256 recipientBalanceBefore = recipient.balance;
        uint256 senderBalanceBefore = address(this).balance;

        // Try to yeet more than we have - this should fail
        // We can't use vm.expectRevert because the error is OutOfFunds (EVM error)
        // Instead, we'll use a low-level call
        (bool success,) = address(this).call(
            abi.encodeWithSignature("_attemptYeet(address,uint256)", recipient, amount)
        );

        assertFalse(success, "Should fail when insufficient balance");
        assertEq(recipient.balance, recipientBalanceBefore, "Recipient balance should not change");
        assertEq(address(this).balance, senderBalanceBefore, "Sender balance should not change");
    }

    function _attemptYeet(address to, uint256 amount) external {
        YOLOTransferLib.yeet(to, amount);
    }

    function test_YeetMultipleTransfers() public {
        address recipient1 = makeAddr("recipient1");
        address recipient2 = makeAddr("recipient2");
        address recipient3 = makeAddr("recipient3");

        uint256 amount1 = 1 ether;
        uint256 amount2 = 2 ether;
        uint256 amount3 = 0.5 ether;

        YOLOTransferLib.yeet(recipient1, amount1);
        assertEq(recipient1.balance, amount1, "First recipient should receive funds");

        YOLOTransferLib.yeet(recipient2, amount2);
        assertEq(recipient2.balance, amount2, "Second recipient should receive funds");

        YOLOTransferLib.yeet(recipient3, amount3);
        assertEq(recipient3.balance, amount3, "Third recipient should receive funds");
    }

    function test_YeetToGasGuzzler() public {
        uint256 amount = 0.3 ether;
        uint256 balanceBefore = address(gasGuzzler).balance;

        // Should succeed regardless of gas consumption in fallback
        YOLOTransferLib.yeet(address(gasGuzzler), amount);

        assertEq(
            address(gasGuzzler).balance,
            balanceBefore + amount,
            "Gas guzzler should receive funds via selfdestruct"
        );
    }

    function testFuzz_YeetVariousAmounts(uint96 amount) public {
        vm.assume(amount > 0);
        vm.assume(amount <= address(this).balance);

        uint256 balanceBefore = recipient.balance;

        YOLOTransferLib.yeet(recipient, amount);

        assertEq(recipient.balance, balanceBefore + amount, "Recipient should receive exact amount");
    }

    function testFuzz_YeetToRandomAddress(address to, uint96 amount) public {
        vm.assume(to != address(0));
        vm.assume(to != PROXY_ADDRESS);
        vm.assume(amount > 0);
        vm.assume(amount <= address(this).balance);

        uint256 balanceBefore = to.balance;

        YOLOTransferLib.yeet(to, amount);

        assertEq(to.balance, balanceBefore + amount, "Address should receive exact amount");
    }

    // Test that funds go to proxy address when proxy doesn't exist (not desired behavior)
    // This test documents the limitation - the library assumes proxy exists
    function test_WhenProxyNotDeployed_FundsGoToProxyAddress() public {
        // Clear the proxy contract code to simulate it not being deployed
        vm.etch(PROXY_ADDRESS, "");
        
        uint256 proxyBalanceBefore = PROXY_ADDRESS.balance;
        uint256 recipientBalanceBefore = recipient.balance;
        
        // When proxy doesn't exist, funds go to proxy address (not recipient)
        YOLOTransferLib.yeet(recipient, 1 ether);
        
        // Funds end up at proxy address, not recipient
        assertEq(PROXY_ADDRESS.balance, proxyBalanceBefore + 1 ether, "Funds should go to proxy address");
        assertEq(recipient.balance, recipientBalanceBefore, "Recipient should not receive funds");
    }

    receive() external payable {}
}
