// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {UtilsHarness} from "../harnesses/UtilsHarness.sol";

contract UtilsTest is Test {
  UtilsHarness internal utils = new UtilsHarness();

  function testRandomIsBelowMaximum() public view {
    assertLt(utils.randomMax(456, 10), 10);
    assertEq(utils.randomMax(456, 1), 0);
  }

  function testRejectsZeroMaximum() public {
    vm.expectRevert("Max must be > 0");
    utils.randomMax(1, 0);
  }
}
