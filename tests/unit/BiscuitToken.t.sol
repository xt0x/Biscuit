// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {IERC721A} from "erc721a/contracts/IERC721A.sol";
import {BiscuitToken} from "../../contracts/BiscuitToken.sol";
import {BiscuitBuilder} from "../../contracts/BiscuitBuilder.sol";
import {IBiscuitBuilder} from "../../contracts/interfaces/IBiscuitBuilder.sol";
import {IBiscuitToken} from "../../contracts/interfaces/IBiscuitToken.sol";
import {BiscuitTestBase} from "../helpers/BiscuitTestBase.sol";

contract BiscuitTokenTest is BiscuitTestBase {
  BiscuitBuilder internal builder;
  BiscuitToken internal token;

  function setUp() public {
    builder = deployBuilder();
    token = new BiscuitToken(address(this), RECEIVER, 500, builder);
  }

  function testConstructorAndRoyalties() public view {
    assertEq(token.owner(), address(this));
    assertEq(address(token.builder()), address(builder));
    assertEq(token.MAX_SUPPLY(), 256);
    assertEq(token.PRICE(), 0.01 ether);
    (address receiver, uint256 amount) = token.royaltyInfo(1, 10_000);
    assertEq(receiver, RECEIVER);
    assertEq(amount, 500);
  }

  function testConstructorCapsRoyalties() public {
    vm.expectRevert("Royalty too high");
    new BiscuitToken(address(this), RECEIVER, 1001, builder);
  }

  function testOnlyOwnerCanChangeBuilder() public {
    BiscuitBuilder next = deployBuilder();
    expectNonOwner();
    token.setBuilder(next);
    vm.expectEmit(address(token));
    emit IBiscuitToken.BuilderUpdated(address(builder), address(next));
    token.setBuilder(next);
    assertEq(address(token.builder()), address(next));
  }

  function testRejectsInvalidBuilder() public {
    vm.expectRevert(
      abi.encodeWithSelector(IBiscuitToken.InvalidBuilderContract.selector, address(0))
    );
    token.setBuilder(IBiscuitBuilder(address(0)));
  }

  function testBuilderRequiresBothDependenciesLocked() public {
    BiscuitBuilder mutableBuilder =
      new BiscuitBuilder(address(this), deployFont(), deployMnemonic());
    token.setBuilder(mutableBuilder);
    vm.expectRevert(IBiscuitToken.BuilderDependenciesNotLocked.selector);
    token.lockBuilder();
    mutableBuilder.lockFont();
    vm.expectRevert(IBiscuitToken.BuilderDependenciesNotLocked.selector);
    token.lockBuilder();
    mutableBuilder.lockMnemonic();
    token.lockBuilder();
    assertTrue(token.isBuilderLocked());
  }

  function testOnlyOwnerCanPermanentlyLockBuilder() public {
    expectNonOwner();
    token.lockBuilder();
    vm.expectEmit(address(token));
    emit IBiscuitToken.BuilderLocked();
    token.lockBuilder();
    assertTrue(token.isBuilderLocked());
    BiscuitBuilder next = deployBuilder();
    vm.expectRevert("Builder is locked");
    token.setBuilder(next);
    vm.expectRevert("Builder is locked");
    token.lockBuilder();
  }

  function testCommitmentIncludesContractAndChain() public view {
    assertEq(
      token.computeEntropyCommitment(ENTROPY),
      keccak256(abi.encode(ENTROPY, address(token), block.chainid))
    );
  }

  function testOnlyOwnerCanConfigureAndLockCommitment() public {
    bytes32 commitment = token.computeEntropyCommitment(ENTROPY);
    expectNonOwner();
    token.setEntropyCommitment(commitment);
    vm.expectRevert(IBiscuitToken.EmptyEntropyCommitment.selector);
    token.setEntropyCommitment(bytes32(0));
    vm.expectRevert(IBiscuitToken.EmptyEntropyCommitment.selector);
    token.lockEntropyCommitment();
    vm.expectEmit(address(token));
    emit IBiscuitToken.EntropyCommitmentUpdated(bytes32(0), commitment);
    token.setEntropyCommitment(commitment);
    expectNonOwner();
    token.lockEntropyCommitment();
    vm.expectEmit(address(token));
    emit IBiscuitToken.EntropyCommitmentLocked(commitment);
    token.lockEntropyCommitment();
    vm.expectRevert(IBiscuitToken.EntropyCommitmentAlreadyLocked.selector);
    token.setEntropyCommitment(keccak256("replacement"));
    vm.expectRevert(IBiscuitToken.EntropyCommitmentAlreadyLocked.selector);
    token.lockEntropyCommitment();
    assertEq(token.entropyCommitment(), commitment);
  }

  function testOnlyOwnerCanToggleMintAndBurn() public {
    expectNonOwner();
    token.setMintActive(true);
    expectNonOwner();
    token.setBurnActive(true);
    configureMint(token, ENTROPY);
    token.setBurnActive(true);
    assertTrue(token.isMintActive());
    assertTrue(token.isBurnActive());
  }

  function testMintRequiresLockedBuilderAndCommitment() public {
    vm.expectRevert(IBiscuitToken.BuilderNotLocked.selector);
    token.setMintActive(true);
    token.lockBuilder();
    token.setEntropyCommitment(token.computeEntropyCommitment(ENTROPY));
    vm.expectRevert(IBiscuitToken.EntropyCommitmentNotLocked.selector);
    token.setMintActive(true);
  }

  function testMintRequiresActiveSaleAndExactPrice() public {
    vm.expectRevert("Biscuit Mint Not Active");
    token.safeMint(1);
    configureMint(token, ENTROPY);
    vm.expectRevert("Insufficient ETH");
    token.safeMint(1);
    uint256 price = token.PRICE();
    vm.expectRevert("Insufficient ETH");
    token.safeMint{value: price + 1}(1);
    uint256 tooMany = token.MAX_SUPPLY() + 1;
    vm.expectRevert("Exceeds token supply");
    token.safeMint(tooMany);
    vm.expectRevert(IERC721A.MintZeroQuantity.selector);
    token.safeMint(0);
  }

  function testSeedsAndMetadataHiddenBeforeReveal() public {
    configureMint(token, ENTROPY);
    mint(token, 2);
    assertEq(token.totalSupply(), 2);
    assertEq(token.ownerOf(0), MINTER);
    (bytes32 seed, uint256 strength) = token.seeds(0);
    assertEq(seed, bytes32(0));
    assertEq(strength, 0);
    vm.expectRevert(IBiscuitToken.EntropyNotRevealed.selector);
    token.tokenURI(0);
    vm.expectRevert(IBiscuitToken.EntropyNotRevealed.selector);
    token.generateSVGImage(0);
    vm.expectRevert(IBiscuitToken.EntropyNotRevealed.selector);
    token.svg(0);
  }

  function testRevealRequiresCommitmentAndAtLeastOneMint() public {
    vm.expectRevert(IBiscuitToken.EntropyCommitmentNotLocked.selector);
    token.revealEntropy(ENTROPY);
    configureMint(token, ENTROPY);
    token.setMintActive(false);
    vm.expectRevert(IBiscuitToken.NoTokensMinted.selector);
    token.revealEntropy(ENTROPY);
  }

  function testAnyoneCanRevealCorrectEntropyOnceAfterMintStops() public {
    configureMint(token, ENTROPY);
    mint(token, 2);
    vm.expectRevert(IBiscuitToken.MintStillActive.selector);
    token.revealEntropy(ENTROPY);
    token.setMintActive(false);
    vm.expectRevert(IBiscuitToken.InvalidEntropyReveal.selector);
    token.revealEntropy(keccak256("different"));
    vm.expectEmit(address(token));
    emit IBiscuitToken.EntropyRevealed(ENTROPY);
    vm.prank(OTHER);
    token.revealEntropy(ENTROPY);
    assertEq(token.collectionEntropy(), ENTROPY);
    assertTrue(token.isEntropyRevealed());
    (bytes32 first, uint256 strength) = token.seeds(0);
    (bytes32 second,) = token.seeds(1);
    assertNotEq(first, second);
    assertGe(strength, 32);
    assertLe(strength, 256);
    (bytes32 missing, uint256 missingStrength) = token.seeds(2);
    assertEq(missing, bytes32(0));
    assertEq(missingStrength, 0);
    vm.expectRevert(IBiscuitToken.EntropyAlreadyRevealed.selector);
    token.revealEntropy(ENTROPY);
    vm.expectRevert(IBiscuitToken.MintFinalized.selector);
    token.setMintActive(true);
  }

  function testBurnRequiresActiveBurnAndAuthorization() public {
    configureMint(token, ENTROPY);
    mint(token, 1);
    vm.expectRevert("Burning is not active");
    vm.prank(MINTER);
    token.burn(0);
    token.setBurnActive(true);
    vm.expectRevert(IERC721A.TransferCallerNotOwnerNorApproved.selector);
    vm.prank(OTHER);
    token.burn(0);
    vm.expectEmit(address(token));
    emit IBiscuitToken.BiscuitBurned(0);
    vm.prank(MINTER);
    token.burn(0);
    vm.expectRevert(IERC721A.OwnerQueryForNonexistentToken.selector);
    token.ownerOf(0);
    assertEq(token.totalSupply(), 0);
  }

  function testBurnCannotReplenishLifetimeSupply() public {
    configureMint(token, ENTROPY);
    token.setBurnActive(true);
    uint256 max = token.MAX_SUPPLY();
    for (uint256 i; i < max; i += 64) {
      mint(token, 64);
    }
    vm.prank(MINTER);
    token.burn(0);
    assertEq(token.totalSupply(), max - 1);
    uint256 price = token.PRICE();
    vm.deal(MINTER, price);
    vm.expectRevert("Exceeds token supply");
    vm.prank(MINTER);
    token.safeMint{value: price}(1);
  }

  function testMetadataRequiresTokenExistence() public {
    vm.expectRevert("URI query for nonexistent token");
    token.tokenURI(0);
    vm.expectRevert("URI query for nonexistent token");
    token.generateSVGImage(0);
    vm.expectRevert("URI query for nonexistent token");
    token.svg(0);
  }

  function testRendersRevealedToken() public {
    configureMint(token, ENTROPY);
    mint(token, 1);
    token.setMintActive(false);
    token.revealEntropy(ENTROPY);
    assertRendering(token.tokenURI(0), "Biscuit #0", token.generateSVGImage(0), token.svg(0));
  }

  function testRoyaltyOwnerAndCap() public {
    expectNonOwner();
    token.setDefaultRoyalty(RECEIVER, 250);
    vm.expectRevert("Royalty too high");
    token.setDefaultRoyalty(RECEIVER, 1001);
    vm.expectEmit(address(token));
    emit IBiscuitToken.DefaultRoyaltySet(OTHER, 250);
    token.setDefaultRoyalty(OTHER, 250);
    (address receiver, uint256 amount) = token.royaltyInfo(1, 10_000);
    assertEq(receiver, OTHER);
    assertEq(amount, 250);
  }

  function testSupportsERC721ERC2981AndERC165() public view {
    assertTrue(token.supportsInterface(0x80ac58cd));
    assertTrue(token.supportsInterface(0x2a55205a));
    assertTrue(token.supportsInterface(0x01ffc9a7));
    assertFalse(token.supportsInterface(0xffffffff));
  }

  function testOnlyOwnerWithdrawsNonzeroProceeds() public {
    vm.expectRevert("No ether left to withdraw");
    token.withdraw();
    configureMint(token, ENTROPY);
    mint(token, 1);
    assertEq(address(token).balance, token.PRICE());
    expectNonOwner();
    token.withdraw();
    uint256 beforeBalance = address(this).balance;
    token.withdraw();
    assertEq(address(token).balance, 0);
    assertEq(address(this).balance, beforeBalance + token.PRICE());
  }
}
