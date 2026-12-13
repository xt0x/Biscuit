// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {Mnemonic} from "../../contracts/Mnemonic.sol";
import {MnemonicHandler} from "./handlers/MnemonicHandler.sol";

contract MnemonicInvariantTest is Test {
  MnemonicHandler internal handler;
  Mnemonic internal mnemonic;

  function setUp() public {
    handler = new MnemonicHandler();
    mnemonic = handler.mnemonic();
    targetContract(address(handler));
  }

  function invariantOnlyDistinctIndicesCompleteAndLockTheList() public view {
    assertEq(mnemonic.wordListCount(), handler.count());
    assertEq(mnemonic.isWordListComplete(), handler.count() == 2048);
    assertEq(mnemonic.isSetWordListLocked(), handler.locked());
    if (handler.locked()) assertTrue(mnemonic.isWordListComplete());
  }
}
