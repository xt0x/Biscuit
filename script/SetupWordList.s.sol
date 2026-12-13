// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Script} from "forge-std/Script.sol";
import {Mnemonic} from "../contracts/Mnemonic.sol";

abstract contract WordListSetup is Script {
  uint256 internal constant WORD_COUNT = 2048;

  function _configureWordList(uint256 limit) internal returns (Mnemonic mnemonic) {
    require(limit > 0 && limit <= WORD_COUNT, "Invalid word batch size");
    string memory path =
      vm.envOr("BISCUIT_WORDLIST_PATH", string("assets/mnemonic/fake-wordlist.json"));
    string[] memory words = vm.parseJsonStringArray(vm.readFile(path), "$");
    require(words.length == WORD_COUNT, "Expected 2048 words");

    address existing = vm.envOr("BISCUIT_MNEMONIC_ADDRESS", address(0));
    mnemonic = existing == address(0) ? new Mnemonic(msg.sender) : Mnemonic(existing);

    // Resume only a matching contiguous prefix. Never overwrite an earlier entry.
    uint16 registered = mnemonic.wordListCount();
    for (uint16 i; i < registered; ++i) {
      require(
        keccak256(bytes(mnemonic.wordList(i))) == keccak256(bytes(words[i])),
        "Existing word differs"
      );
    }
    if (mnemonic.isSetWordListLocked()) {
      require(registered == WORD_COUNT, "Incomplete locked word list");
      return mnemonic;
    }

    require(mnemonic.owner() == msg.sender, "Unexpected word list owner");
    for (uint16 i = registered; i < WORD_COUNT && i < registered + limit; ++i) {
      mnemonic.setWordList(i, bytes(words[i]));
    }
    if (mnemonic.isWordListComplete()) mnemonic.lockWordList();
  }
}

contract SetupWordList is WordListSetup {
  function run() external returns (Mnemonic mnemonic) {
    uint256 limit = vm.envOr("BISCUIT_MAX_WORDS", WORD_COUNT);
    vm.startBroadcast(msg.sender);
    mnemonic = _configureWordList(limit);
    vm.stopBroadcast();
  }
}
