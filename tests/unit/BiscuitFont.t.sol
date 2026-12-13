// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {BiscuitFont} from "../../contracts/BiscuitFont.sol";
import {IBiscuitFont} from "../../contracts/interfaces/IBiscuitFont.sol";
import {BiscuitTestBase} from "../helpers/BiscuitTestBase.sol";
import {SSTORE2Harness} from "../harnesses/SSTORE2Harness.sol";
import {StopCode} from "../mocks/StopCode.sol";

contract BiscuitFontTest is BiscuitTestBase {
  BiscuitFont internal font;
  SSTORE2Harness internal store;

  function setUp() public {
    font = new BiscuitFont(address(this));
    store = new SSTORE2Harness();
  }

  function testTracksPagesSeparately() public {
    assertEq(font.lettersCount(), 0);
    assertEq(font.digitsCount(), 0);
    font.addLetters("L1");
    font.addDigits("D1");
    assertEq(font.lettersCount(), 1);
    assertEq(font.digitsCount(), 1);
    font.addLettersFromPointer(store.write("L2"), 2);
    assertEq(font.lettersCount(), 2);
    assertEq(font.digitsCount(), 1);
  }

  function testRejectsEmptyLetters() public {
    vm.expectRevert(IBiscuitFont.EmptyBytes.selector);
    font.addLetters("");
  }

  function testRejectsEmptyDigits() public {
    vm.expectRevert(IBiscuitFont.EmptyBytes.selector);
    font.addDigits("");
  }

  function testOnlyOwnerCanAppendPages() public {
    expectNonOwner();
    font.addLetters("L1");
    expectNonOwner();
    font.addDigits("D1");
  }

  function testCannotLockIncompleteFont() public {
    vm.expectRevert(IBiscuitFont.FontDataIncomplete.selector);
    font.lockFontData();
    font.addLetters("L");
    vm.expectRevert(IBiscuitFont.FontDataIncomplete.selector);
    font.lockFontData();
    assertFalse(font.isFontDataLocked());
  }

  function testLockIsPermanentForAllWrites() public {
    font.addLetters("L");
    font.addDigits("D");
    expectNonOwner();
    font.lockFontData();
    vm.expectEmit(address(font));
    emit IBiscuitFont.FontDataLocked();
    font.lockFontData();
    assertTrue(font.isFontDataLocked());
    address pointer = store.write("x");
    vm.expectRevert(IBiscuitFont.FontDataIsLocked.selector);
    font.addLetters("x");
    vm.expectRevert(IBiscuitFont.FontDataIsLocked.selector);
    font.addDigits("x");
    vm.expectRevert(IBiscuitFont.FontDataIsLocked.selector);
    font.addLettersFromPointer(pointer, 1);
    vm.expectRevert(IBiscuitFont.FontDataIsLocked.selector);
    font.addDigitsFromPointer(pointer, 1);
    vm.expectRevert(IBiscuitFont.FontDataIsLocked.selector);
    font.lockFontData();
    assertEq(font.letters(), bytes("L"));
    assertEq(font.digits(), bytes("D"));
  }

  function testLettersPageEventIncludesCumulativeBytes() public {
    vm.expectEmit(address(font));
    emit IBiscuitFont.LettersPageAdded(0, 2);
    font.addLetters("L1");
    vm.expectEmit(address(font));
    emit IBiscuitFont.LettersPageAdded(1, 5);
    font.addLetters("abc");
  }

  function testDigitsPageEventIncludesCumulativeBytes() public {
    vm.expectEmit(address(font));
    emit IBiscuitFont.DigitsPageAdded(0, 2);
    font.addDigits("D1");
    vm.expectEmit(address(font));
    emit IBiscuitFont.DigitsPageAdded(1, 5);
    font.addDigits("123");
  }

  function testOnlyOwnerCanAppendPointers() public {
    address pointer = store.write("P1");
    expectNonOwner();
    font.addLettersFromPointer(pointer, 2);
    expectNonOwner();
    font.addDigitsFromPointer(pointer, 2);
  }

  function testRejectsZeroPointer() public {
    vm.expectRevert(IBiscuitFont.ZeroPointer.selector);
    font.addLettersFromPointer(address(0), 1);
  }

  function testRejectsAccountWithoutCode() public {
    vm.expectRevert(IBiscuitFont.BadLength.selector);
    font.addLettersFromPointer(OTHER, 1);
  }

  function testRejectsStopOnlyPointer() public {
    address pointer = address(new StopCode());
    vm.expectRevert(IBiscuitFont.BadLength.selector);
    font.addLettersFromPointer(pointer, 1);
  }

  function testRejectsZeroLength() public {
    address pointer = store.write("1234");
    vm.expectRevert(IBiscuitFont.BadLength.selector);
    font.addDigitsFromPointer(pointer, 0);
  }

  function testRejectsMismatchedLength() public {
    address pointer = store.write("abcd");
    vm.expectRevert(IBiscuitFont.BadLength.selector);
    font.addLettersFromPointer(pointer, 5);
  }

  function testConcatenatesLetterPointers() public {
    font.addLettersFromPointer(store.write("Hello "), 6);
    font.addLettersFromPointer(store.write("World"), 5);
    assertEq(font.letters(), bytes("Hello World"));
  }

  function testReadsLettersFromPointer() public {
    font.addLettersFromPointer(store.write("ABC"), 3);
    assertEq(font.letters(), bytes("ABC"));
  }

  function testConcatenatesDigitPages() public {
    font.addDigits("123");
    font.addDigits("456");
    assertEq(font.digits(), bytes("123456"));
  }

  function testReadsDigitsFromPointer() public {
    font.addDigitsFromPointer(store.write("789"), 3);
    assertEq(font.digits(), bytes("789"));
  }

  function testLargeMultiPagePayload() public {
    bytes memory expected;
    for (uint256 page; page < 3; ++page) {
      bytes memory chunk = new bytes(2048);
      for (uint256 i; i < chunk.length; ++i) {
        chunk[i] = bytes1(uint8(0xab + 0x22 * page));
      }
      font.addLetters(chunk);
      expected = bytes.concat(expected, chunk);
    }
    assertEq(font.letters(), expected);
  }
}
