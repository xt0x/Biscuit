// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {Mnemonic} from "../../contracts/Mnemonic.sol";

contract MnemonicIntegrationTest is Test {
  Mnemonic internal mnemonic;

  function setUp() public {
    mnemonic = new Mnemonic(address(this));
    mnemonic.setWordList(0, "word0");
    mnemonic.setWordList(1, "word1");
  }

  function testMnemonicReadsStoredWords() public view {
    assertEq(mnemonic.wordList(0), "word0");
    assertEq(mnemonic.indexOfWordList("word0"), 0);
  }

  function testMnemonicUsesLibrary() public view {
    string[] memory words = mnemonic.generateMnemonic(32, bytes32(0));
    assertEq(words.length, 3);
    assertEq(mnemonic.isValidMnemonic(words), hex"00000000");
  }
}
