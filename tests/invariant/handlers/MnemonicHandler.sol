// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {TestBase} from "forge-std/Base.sol";
import {Mnemonic} from "../../../contracts/Mnemonic.sol";

/// @dev Use a real, nearly complete list so a short sequence can reach the lock.
contract MnemonicHandler is TestBase {
  Mnemonic public immutable mnemonic;
  uint16 public count;
  bool public locked;
  mapping(uint16 => bool) internal written;

  constructor() {
    mnemonic = new Mnemonic(address(this));
    for (uint16 i; i < 2044; ++i) {
      mnemonic.setWordList(i, bytes(vm.toString(i)));
    }
    count = 2044;
  }

  function register(uint8 position, uint8 version) external {
    uint16 index = 2044 + uint16(position % 4);
    bytes memory word = abi.encodePacked(vm.toString(index), "-", vm.toString(version));
    if (locked) {
      vm.expectRevert(Mnemonic.WordListLocked.selector);
    } else if (!written[index]) {
      written[index] = true;
      ++count;
    }
    mnemonic.setWordList(index, word);
  }

  function lock(bool conditional) external {
    if (locked) {
      vm.expectRevert(Mnemonic.WordListLocked.selector);
    } else if (count != 2048) {
      vm.expectRevert(abi.encodeWithSelector(Mnemonic.WordListIncomplete.selector, count));
    } else {
      locked = true;
    }
    if (conditional) mnemonic.lockWordListIfComplete();
    else mnemonic.lockWordList();
  }
}
