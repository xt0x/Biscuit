// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {SSTORE2} from "../../contracts/libraries/SSTORE2.sol";

contract SSTORE2Test is Test {
  function testReadsExcludeTheStopPrefix() public {
    address ptr = SSTORE2.write(hex"00aabbcc");
    assertEq(ptr.code, hex"0000aabbcc");
    assertEq(SSTORE2.read(ptr), hex"00aabbcc");
    assertEq(SSTORE2.read(ptr, 2), hex"bbcc");
    assertEq(SSTORE2.read(ptr, 1, 3), hex"aabb");
  }

  function testEmptyDataHasOneByteOfCode() public {
    address ptr = SSTORE2.write("");
    assertEq(ptr.code.length, 1);
    assertEq(SSTORE2.read(ptr).length, 0);
  }
}
