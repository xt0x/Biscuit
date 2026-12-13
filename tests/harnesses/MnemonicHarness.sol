// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Mnemonic} from "../../contracts/Mnemonic.sol";

/// @title Mnemonic Test Harness
/// @notice Exposes the registration count to exercise complete-wordlist lock behavior.
contract MnemonicHarness is Mnemonic {
  constructor(address initialOwner) Mnemonic(initialOwner) {}

  function setWordListCountForTest(uint16 count) external {
    wordListCount = count;
  }
}
