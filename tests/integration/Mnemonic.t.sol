// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {Mnemonic} from "../../contracts/Mnemonic.sol";
import {BIP39Storage} from "../../contracts/libraries/BIP39Storage.sol";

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

  function testPartialListCannotBeLocked() public {
    string[] memory words = mnemonic.generateMnemonic(32, bytes32(0));
    assertEq(mnemonic.isValidMnemonic(words), hex"00000000");
    vm.expectRevert(abi.encodeWithSelector(Mnemonic.WordListIncomplete.selector, 2));
    mnemonic.lockWordList();
  }

  function testMissingListCannotGenerateWords() public {
    Mnemonic empty = new Mnemonic(address(this));
    vm.expectRevert(BIP39Storage.NotFoundWord.selector);
    empty.generateMnemonic(32, bytes32(0));
  }

  function testPartialListRejectsUnknownWords() public {
    string[] memory words = mnemonic.generateMnemonic(32, bytes32(0));
    words[1] = "missing";
    vm.expectRevert(BIP39Storage.NotFoundWord.selector);
    mnemonic.isValidMnemonic(words);
  }

  function testFullWordListRoundTrip() public {
    string[] memory list =
      vm.parseJsonStringArray(vm.readFile("assets/mnemonic/fake-wordlist.json"), "$");
    assertEq(list.length, 2048);
    for (uint16 i; i < list.length; ++i) {
      mnemonic.setWordList(i, bytes(list[i]));
    }
    assertTrue(mnemonic.isWordListComplete());
    assertEq(mnemonic.wordListCount(), 2048);
    mnemonic.lockWordListIfComplete();
    assertTrue(mnemonic.isSetWordListLocked());
    bytes32 seed = keccak256("Biscuit integration");
    string[] memory words = mnemonic.generateMnemonic(256, seed);
    assertEq(words.length, 24);
    assertEq(mnemonic.isValidMnemonic(words), abi.encodePacked(seed));
  }
}
