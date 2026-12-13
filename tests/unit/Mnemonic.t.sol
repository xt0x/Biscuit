// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Mnemonic} from "../../contracts/Mnemonic.sol";
import {IMnemonic} from "../../contracts/interfaces/IMnemonic.sol";
import {BIP39} from "../../contracts/libraries/BIP39.sol";
import {BIP39Storage} from "../../contracts/libraries/BIP39Storage.sol";
import {BiscuitTestBase} from "../helpers/BiscuitTestBase.sol";
import {MnemonicHarness} from "../harnesses/MnemonicHarness.sol";

contract MnemonicTest is BiscuitTestBase {
  MnemonicHarness internal mnemonic;

  function setUp() public {
    mnemonic = new MnemonicHarness(address(this));
  }

  function testOnlyOwnerCanSetOrLock() public {
    expectNonOwner();
    mnemonic.setWordList(0, "word0");
    expectNonOwner();
    mnemonic.lockWordList();
    expectNonOwner();
    mnemonic.lockWordListIfComplete();
  }

  function testRejectsEmptyWord() public {
    vm.expectRevert(BIP39Storage.EmptyWord.selector);
    mnemonic.setWordList(0, "");
    assertEq(mnemonic.wordListCount(), 0);
  }

  function testRejectsOutOfRangeIndex() public {
    vm.expectRevert(abi.encodeWithSelector(BIP39Storage.WordIndexOutOfRange.selector, 2048));
    mnemonic.setWordList(2048, "invalid");
    assertEq(mnemonic.wordListCount(), 0);
  }

  function testOverwriteDoesNotIncreaseCount() public {
    mnemonic.setWordList(1, "word1");
    assertEq(mnemonic.wordList(1), "word1");
    assertEq(mnemonic.indexOfWordList("word1"), 1);
    mnemonic.setWordList(1, "new");
    assertEq(mnemonic.wordListCount(), 1);
    assertEq(mnemonic.indexOfWordList("new"), 1);
    vm.expectRevert(BIP39Storage.NotFoundWord.selector);
    mnemonic.indexOfWordList("word1");
  }

  function testRejectsMissingEntries() public {
    vm.expectRevert(BIP39Storage.NotFoundWord.selector);
    mnemonic.wordList(1);
    vm.expectRevert(BIP39Storage.NotFoundWord.selector);
    mnemonic.indexOfWordList("word1");
  }

  function testRejectsEmptyLookup() public {
    vm.expectRevert(BIP39Storage.EmptyWord.selector);
    mnemonic.indexOfWordList("");
  }

  function testBothLockMethodsRequireAllWords() public {
    mnemonic.setWordListCountForTest(2047);
    assertFalse(mnemonic.isWordListComplete());
    bytes memory reason = abi.encodeWithSelector(Mnemonic.WordListIncomplete.selector, 2047);
    vm.expectRevert(reason);
    mnemonic.lockWordList();
    vm.expectRevert(reason);
    mnemonic.lockWordListIfComplete();
    assertFalse(mnemonic.isSetWordListLocked());
  }

  function testCompleteListLocksPermanently() public {
    mnemonic.setWordListCountForTest(2048);
    vm.expectEmit(address(mnemonic));
    emit IMnemonic.SetWordListLocked();
    mnemonic.lockWordList();
    assertTrue(mnemonic.isSetWordListLocked());
    vm.expectRevert(Mnemonic.WordListLocked.selector);
    mnemonic.setWordList(0, "word0");
    vm.expectRevert(Mnemonic.WordListLocked.selector);
    mnemonic.lockWordList();
    vm.expectRevert(Mnemonic.WordListLocked.selector);
    mnemonic.lockWordListIfComplete();
  }

  function testRejectsInvalidStrength() public {
    vm.expectPartialRevert(BIP39.InvalidStrengthValue.selector);
    mnemonic.generateMnemonic(33, bytes32(0));
  }

  function testRejectsInvalidLength() public {
    vm.expectPartialRevert(BIP39.InvalidMnemonicLength.selector);
    mnemonic.isValidMnemonic(new string[](2));
  }

  function testRoundTripOnPartialList() public {
    mnemonic.setWordList(0, "word0");
    mnemonic.setWordList(1, "word1");
    string[] memory words = mnemonic.generateMnemonic(32, bytes32(0));
    assertEq(words.length, 3);
    assertEq(mnemonic.isValidMnemonic(words), hex"00000000");
  }

  function testRejectsUnknownWord() public {
    mnemonic.setWordList(0, "word0");
    string[] memory words = new string[](3);
    words[0] = "word0";
    words[1] = "missing";
    words[2] = "word0";
    vm.expectRevert(BIP39Storage.NotFoundWord.selector);
    mnemonic.isValidMnemonic(words);
  }
}
