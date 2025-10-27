// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

library YOLOTransferLib {

    function yeet(address to, uint256 amount) internal {
        assembly {
            let ptr := mload(0x40)
            mstore(ptr, to)
            // call(gas, to, value, inputPtr, inputLen, outputPtr, outputLen)
            let success := call(
                gas(),
                0xC0DeCA4a96FB10A5b62C6D5Ed5D97C2f9e000c46,
                amount,
                ptr,
                0x20,
                0x00,
                0x00
            )

            if iszero(success) {
                revert(0, 0)
            }
        }
    }

}