// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {BiscuitBuilder} from "../../contracts/BiscuitBuilder.sol";
import {BiscuitFont} from "../../contracts/BiscuitFont.sol";
import {Mnemonic} from "../../contracts/Mnemonic.sol";
import {IBiscuitBuilder} from "../../contracts/interfaces/IBiscuitBuilder.sol";
import {IBiscuitFont} from "../../contracts/interfaces/IBiscuitFont.sol";
import {IMnemonic} from "../../contracts/interfaces/IMnemonic.sol";
import {BiscuitTestBase} from "../helpers/BiscuitTestBase.sol";

contract BiscuitBuilderTest is BiscuitTestBase {
  BiscuitBuilder internal builder;
  BiscuitFont internal font;
  IMnemonic internal mnemonic;

  function setUp() public {
    font = deployFont();
    mnemonic = deployMnemonic();
    builder = new BiscuitBuilder(address(this), font, mnemonic);
  }

  function testConstructor() public view {
    assertEq(builder.owner(), address(this));
    assertEq(address(builder.font()), address(font));
    assertEq(address(builder.mnemonic()), address(mnemonic));
    assertFalse(builder.isFontLocked());
    assertFalse(builder.isMnemonicLocked());
  }

  function testSetFontByOwnerEmitsChange() public {
    BiscuitFont next = deployFont();
    expectNonOwner();
    builder.setFont(next);
    vm.expectEmit(address(builder));
    emit IBiscuitBuilder.SetFontUpdated(address(font), address(next));
    builder.setFont(next);
    assertEq(address(builder.font()), address(next));
  }

  function testRejectsFontWithoutCode() public {
    vm.expectRevert(
      abi.encodeWithSelector(IBiscuitBuilder.InvalidFontContract.selector, address(0))
    );
    builder.setFont(IBiscuitFont(address(0)));
  }

  function testCannotLockMutableFontData() public {
    BiscuitFont next = new BiscuitFont(address(this));
    next.addLetters("L");
    next.addDigits("D");
    builder.setFont(next);
    vm.expectRevert(IBiscuitBuilder.FontDataNotLocked.selector);
    builder.lockFont();
  }

  function testOwnerCanLockFontOnce() public {
    expectNonOwner();
    builder.lockFont();
    vm.expectEmit(address(builder));
    emit IBiscuitBuilder.FontLocked();
    builder.lockFont();
    assertTrue(builder.isFontLocked());
    vm.expectRevert("Font is locked");
    builder.lockFont();
  }

  function testSetMnemonicByOwnerEmitsChange() public {
    IMnemonic next = deployMnemonic();
    expectNonOwner();
    builder.setMnemonic(next);
    vm.expectEmit(address(builder));
    emit IBiscuitBuilder.SetMnemonicUpdated(address(mnemonic), address(next));
    builder.setMnemonic(next);
    assertEq(address(builder.mnemonic()), address(next));
  }

  function testRejectsMnemonicWithoutCode() public {
    vm.expectRevert(
      abi.encodeWithSelector(IBiscuitBuilder.InvalidMnemonicContract.selector, address(0))
    );
    builder.setMnemonic(IMnemonic(address(0)));
  }

  function testCannotLockIncompleteWordList() public {
    builder.setMnemonic(new Mnemonic(address(this)));
    vm.expectRevert(IBiscuitBuilder.MnemonicDataNotLocked.selector);
    builder.lockMnemonic();
  }

  function testOwnerCanLockMnemonicOnce() public {
    expectNonOwner();
    builder.lockMnemonic();
    vm.expectEmit(address(builder));
    emit IBiscuitBuilder.MnemonicLocked();
    builder.lockMnemonic();
    assertTrue(builder.isMnemonicLocked());
    vm.expectRevert("Mnemonic is locked");
    builder.lockMnemonic();
  }

  function testCannotReplaceLockedDependencies() public {
    BiscuitFont otherFont = deployFont();
    IMnemonic otherMnemonic = deployMnemonic();
    builder.lockFont();
    builder.lockMnemonic();
    vm.expectRevert("Font is locked");
    builder.setFont(otherFont);
    vm.expectRevert("Mnemonic is locked");
    builder.setMnemonic(otherMnemonic);
    assertEq(address(builder.font()), address(font));
    assertEq(address(builder.mnemonic()), address(mnemonic));
  }

  function testRendersMetadataAndEmbeddedImage() public view {
    IBiscuitBuilder.Seed memory seed = builder.generateSeed(1);
    assertRendering(
      builder.tokenURI(7, seed), "Biscuit #7", builder.generateSVGImage(seed), builder.svg(seed)
    );
  }

  function testPreviewUsesZeroEntropy() public view {
    IBiscuitBuilder.Seed memory seed = builder.generateSeed(99);
    assertEq(seed.mnemonicSeed, builder.generateSeedFromEntropy(99, bytes32(0)).mnemonicSeed);
    assertGe(seed.mnemonicStrength, 32);
    assertLe(seed.mnemonicStrength, 256);
    assertEq(seed.mnemonicStrength % 32, 0);
  }

  function testSeedDependsOnEntropy() public view {
    bytes32 a = keccak256("a");
    bytes32 b = keccak256("b");
    IBiscuitBuilder.Seed memory first = builder.generateSeedFromEntropy(99, a);
    assertEq(first.mnemonicSeed, builder.generateSeedFromEntropy(99, a).mnemonicSeed);
    assertNotEq(first.mnemonicSeed, builder.generateSeedFromEntropy(99, b).mnemonicSeed);
  }
}
