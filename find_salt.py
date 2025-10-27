#!/usr/bin/env python3
"""
Find a salt for CREATE2 deployment to get an address starting with "C0DE"

CREATE2 address calculation:
address = keccak256(0xff ++ deployer_address ++ salt ++ keccak256(init_code))[12:]
"""

import os
import subprocess
from concurrent.futures import ThreadPoolExecutor, as_completed
from threading import Lock
from eth_utils import keccak, to_checksum_address

# CREATE2 deployer from foundry.toml
DEPLOYER = "0x4e59b44847b379578588920cA78FbF26c0B4956C"
TARGET_PREFIX = "C0DE"

# Multithreading configuration
NUM_THREADS = os.cpu_count() or 4  # Use all available CPU cores
CHUNK_SIZE = 10000  # Number of salts each worker checks before reporting

def get_init_code():
    """Get the init code (creation bytecode) for TransferProxy.sol"""
    # Compile the contract first
    print("Compiling TransferProxy.sol...")
    result = subprocess.run(
        ["forge", "build", "--force"],
        capture_output=True,
        text=True
    )

    if result.returncode != 0:
        print(f"Compilation failed: {result.stderr}")
        return None

    # Read the compiled bytecode
    artifact_path = "out/TransferProxy.sol/TransferProxy.json"

    if not os.path.exists(artifact_path):
        print(f"Artifact not found at {artifact_path}")
        return None

    import json
    with open(artifact_path, 'r') as f:
        artifact = json.load(f)

    # Get the bytecode (this is the init code for deployment)
    bytecode = artifact['bytecode']['object']

    # Remove '0x' prefix if present
    if bytecode.startswith('0x'):
        bytecode = bytecode[2:]

    return bytes.fromhex(bytecode)

def compute_create2_address(deployer, salt, init_code_hash):
    """
    Compute CREATE2 address
    address = keccak256(0xff ++ deployer_address ++ salt ++ init_code_hash)[12:]
    """
    deployer_bytes = bytes.fromhex(deployer[2:] if deployer.startswith('0x') else deployer)
    salt_bytes = salt.to_bytes(32, byteorder='big')

    # Construct: 0xff ++ deployer ++ salt ++ init_code_hash
    data = b'\xff' + deployer_bytes + salt_bytes + init_code_hash

    # Hash and take last 20 bytes (address)
    hash_result = keccak(data)
    address_bytes = hash_result[12:]

    return '0x' + address_bytes.hex()

def search_salt_range(start_salt, end_salt, deployer, init_code_hash, target_prefix):
    """
    Search for a matching salt in the given range.
    Returns (salt, address) if found, otherwise (None, None).
    """
    for salt in range(start_salt, end_salt):
        address = compute_create2_address(deployer, salt, init_code_hash)

        # Check if address starts with target prefix (case-insensitive)
        if address[2:2+len(target_prefix)].upper() == target_prefix.upper():
            checksum_address = to_checksum_address(address)
            return salt, checksum_address

    return None, None

def find_salt():
    """Find a salt that produces an address starting with TARGET_PREFIX using multithreading"""

    # Get init code
    init_code = get_init_code()
    if init_code is None:
        return None, None

    print(f"Init code length: {len(init_code)} bytes")

    # Hash the init code
    init_code_hash = keccak(init_code)
    print(f"Init code hash: 0x{init_code_hash.hex()}")

    print(f"\nSearching for salt that produces address starting with '{TARGET_PREFIX}'...")
    print(f"Using {NUM_THREADS} threads\n")

    # Thread-safe counter for total attempts
    attempts_lock = Lock()
    total_attempts = 0

    with ThreadPoolExecutor(max_workers=NUM_THREADS) as executor:
        futures = []
        current_salt = 0

        # Submit initial batch of work
        for _ in range(NUM_THREADS * 2):  # Queue up 2x work per thread
            future = executor.submit(
                search_salt_range,
                current_salt,
                current_salt + CHUNK_SIZE,
                DEPLOYER,
                init_code_hash,
                TARGET_PREFIX
            )
            futures.append(future)
            current_salt += CHUNK_SIZE

        # Process completed futures and submit new work
        while futures:
            for future in as_completed(futures):
                salt, address = future.result()

                with attempts_lock:
                    total_attempts += CHUNK_SIZE

                    # Progress update
                    if total_attempts % (CHUNK_SIZE * 10) == 0:
                        print(f"  Checked {total_attempts:,} salts...")

                futures.remove(future)

                if salt is not None:
                    # Found a match! Cancel remaining work
                    print(f"\n✓ Found matching address!")
                    print(f"  Salt: {salt} (0x{salt:064x})")
                    print(f"  Address: {address}")
                    print(f"  Attempts: ~{total_attempts:,}")

                    # Cancel all pending futures
                    for f in futures:
                        f.cancel()

                    executor.shutdown(wait=False, cancel_futures=True)
                    return salt, address

                # Submit more work to keep threads busy
                future = executor.submit(
                    search_salt_range,
                    current_salt,
                    current_salt + CHUNK_SIZE,
                    DEPLOYER,
                    init_code_hash,
                    TARGET_PREFIX
                )
                futures.append(future)
                current_salt += CHUNK_SIZE
                break  # Exit for loop to check as_completed again

    return None, None

if __name__ == "__main__":
    print("=" * 60)
    print("CREATE2 Salt Finder for TransferProxy.sol")
    print("=" * 60)
    print(f"Deployer: {DEPLOYER}")
    print(f"Target prefix: {TARGET_PREFIX}")
    print("=" * 60)

    salt, address = find_salt()

    if salt is not None:
        print("\n" + "=" * 60)
        print("RESULT")
        print("=" * 60)
        print(f"Salt: {salt}")
        print(f"Salt (hex): 0x{salt:064x}")
        print(f"Deployment address: {address}")
        print("=" * 60)
