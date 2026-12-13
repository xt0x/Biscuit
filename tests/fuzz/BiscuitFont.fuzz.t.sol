// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {BiscuitFont} from "../../contracts/BiscuitFont.sol";
import {SSTORE2} from "../../contracts/libraries/SSTORE2.sol";

contract BiscuitFontFuzzTest is Test {
  function testFuzzConcatenation(bytes memory a, bytes memory b) public {
    // Keep the pages nonempty, including for the empty input corpus.
    bytes memory left = bytes.concat(hex"00", a);
    bytes memory right = bytes.concat(b, hex"ff");
    BiscuitFont font = new BiscuitFont(address(this));
    font.addLetters(left);
    font.addLettersFromPointer(SSTORE2.write(right), right.length);
    font.addDigits(right);
    font.addDigits(left);
    font.lockFontData();
    assertEq(font.letters(), bytes.concat(left, right));
    assertEq(font.digits(), bytes.concat(right, left));
  }
}
