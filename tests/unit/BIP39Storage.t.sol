// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {BIP39Storage} from "../../contracts/libraries/BIP39Storage.sol";
import {BIP39StorageHarness} from "../harnesses/BIP39StorageHarness.sol";

contract BIP39StorageTest is Test {
  BIP39StorageHarness internal store = new BIP39StorageHarness();

  function testStoresWordsAtBothBoundaries() public {
    vm.expectEmit(address(store));
    emit BIP39Storage.WordListSet(0, "first");
    store.setWordList(0, "first");
    store.setWordList(2047, "last");
    assertEq(store.wordList(0), "first");
    assertEq(store.indexOfWordList("first"), 0);
    assertEq(store.wordList(2047), "last");
    assertEq(store.indexOfWordList("last"), 2047);
  }

  function testRejectsEmptyWord() public {
    vm.expectRevert(BIP39Storage.EmptyWord.selector);
    store.setWordList(0, "");
  }

  function testRejectsOutOfRangeIndex() public {
    vm.expectRevert(abi.encodeWithSelector(BIP39Storage.WordIndexOutOfRange.selector, 2048));
    store.setWordList(2048, "word");
  }

  function testOnlyAllowsDuplicateAtSameIndex() public {
    store.setWordList(0, "same");
    store.setWordList(0, "same");
    vm.expectRevert(abi.encodeWithSelector(BIP39Storage.DuplicateWord.selector, bytes("same")));
    store.setWordList(1, "same");
    assertEq(store.indexOfWordList("same"), 0);
  }

  function testOverwriteClearsReverseLookup() public {
    store.setWordList(1, "old");
    store.setWordList(1, "new");
    vm.expectRevert(BIP39Storage.NotFoundWord.selector);
    store.indexOfWordList("old");
    assertEq(store.indexOfWordList("new"), 1);
    store.setWordList(2, "old");
    assertEq(store.indexOfWordList("old"), 2);
  }

  function testMissingEntriesRevert() public {
    vm.expectRevert(BIP39Storage.NotFoundWord.selector);
    store.wordList(1);
    vm.expectRevert(BIP39Storage.NotFoundWord.selector);
    store.indexOfWordList("missing");
  }

  function testEmptyLookupReverts() public {
    vm.expectRevert(BIP39Storage.EmptyWord.selector);
    store.indexOfWordList("");
  }
}
