# YOLOTransfer

Force-send ETH to any contract without triggering `receive()` or `fallback()` functions using `selfdestruct`.

## How It Works

The [`TransferProxy`](src/TransferProxy.sol) contract uses `selfdestruct` to force ETH into a target address, bypassing normal transfer mechanisms. This works even if the target contract would normally reject transfers or consume excessive gas in its fallback function.

See [`YOLOTransferLib.yeet()`](src/YOLOTransferLib.sol#L6) for the library interface and [`TestSend.s.sol`](script/TestSend.s.sol) for usage examples.