// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {BIP39} from "../../contracts/libraries/BIP39.sol";
import {BIP39Storage} from "../../contracts/libraries/BIP39Storage.sol";
import {BIP39Harness} from "../harnesses/BIP39Harness.sol";

contract BIP39Test is Test {
  BIP39Harness internal codec;

  function setUp() public {
    codec = new BIP39Harness();
    codec.setWordList(0, "word0");
    codec.setWordList(1, "word1");
  }

  function testInvalidStrength() public {
    uint256[3] memory invalid = [uint256(0), 33, 288];
    for (uint256 i; i < invalid.length; ++i) {
      vm.expectRevert(
        abi.encodeWithSelector(
          BIP39.InvalidStrengthValue.selector,
          "Must be a multiple of 32 between 32 and 256, but it is not",
          invalid[i]
        )
      );
      codec.generate(invalid[i], bytes32(0));
    }
  }

  function testInvalidWordCount() public {
    vm.expectRevert(
      abi.encodeWithSelector(
        BIP39.InvalidMnemonicLength.selector,
        "Must be a multiple of 3 between 3 and 24, but it is not",
        2
      )
    );
    codec.toEntropy(new string[](2));
  }

  function testUnknownWord() public {
    string[] memory words = codec.generate(32, bytes32(0));
    words[1] = "missing";
    vm.expectRevert(BIP39Storage.NotFoundWord.selector);
    codec.toEntropy(words);
  }

  function testThreeWordRoundTrip() public view {
    string[] memory words = codec.generate(32, bytes32(0));
    assertEq(words.length, 3);
    assertEq(words[0], "word0");
    assertEq(words[1], "word0");
    assertEq(words[2], "word1");
    assertEq(codec.toEntropy(words), hex"00000000");
  }

  function testChecksumMismatch() public {
    string[] memory words = codec.generate(32, bytes32(0));
    words[2] = "word0";
    vm.expectRevert(BIP39.ChecksumMismatch.selector);
    codec.toEntropy(words);
  }
}
