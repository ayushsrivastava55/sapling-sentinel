#!/usr/bin/env python3
"""Compute StarkNet entrypoint selector from function name.

Usage:
  python scripts/get_selector.py submit_root

Outputs 0x-prefixed hex selector.
"""
import sys
from starkware.crypto.signature.signature import pedersen_hash
from starkware.python.utils import to_bytes
from starkware.starknet.public.abi import get_selector_from_name

def main():
    if len(sys.argv) != 2:
        print("usage: get_selector.py <function_name>")
        sys.exit(1)
    name = sys.argv[1]
    selector = hex(get_selector_from_name(name))
    print(selector)

if __name__ == "__main__":
    main()
