// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {BIP39Harness} from "../harnesses/BIP39Harness.sol";

contract BIP39FuzzTest is Test {
  BIP39Harness internal codec;

  function setUp() public {
    codec = new BIP39Harness();
    for (uint16 i; i < 2048; ++i) {
      codec.setWordList(i, bytes(vm.toString(i)));
    }
  }

  function testFuzzRoundTripAtEveryStrength(bytes32 seed, uint8 index) public view {
    uint256 strength = (uint256(index) % 8 + 1) * 32;
    string[] memory words = codec.generate(strength, seed);
    assertEq(words.length, strength / 32 * 3);
    bytes memory entropy = codec.toEntropy(words);
    assertEq(entropy.length, strength / 8);
    for (uint256 i; i < entropy.length; ++i) {
      assertEq(entropy[i], seed[i]);
    }
  }
}
