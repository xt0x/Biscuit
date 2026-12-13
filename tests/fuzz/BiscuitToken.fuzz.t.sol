// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {BiscuitBuilder} from "../../contracts/BiscuitBuilder.sol";
import {BiscuitToken} from "../../contracts/BiscuitToken.sol";
import {IBiscuitBuilder} from "../../contracts/interfaces/IBiscuitBuilder.sol";
import {BiscuitTestBase} from "../helpers/BiscuitTestBase.sol";

contract BiscuitTokenFuzzTest is BiscuitTestBase {
  BiscuitBuilder internal builder;
  BiscuitToken internal token;

  function setUp() public {
    builder = deployBuilder();
    token = new BiscuitToken(address(this), RECEIVER, 500, builder);
  }

  function testFuzzRevealDerivesPerTokenSeed(bytes32 entropy, uint8 index) public {
    configureMint(token, entropy);
    uint256 id = index;
    mint(token, id + 1);
    token.setMintActive(false);
    token.revealEntropy(entropy);
    bytes32 input = keccak256(abi.encode(entropy, address(token), block.chainid, id));
    IBiscuitBuilder.Seed memory expected = builder.generateSeedFromEntropy(id, input);
    (bytes32 seed, uint256 strength) = token.seeds(id);
    assertEq(seed, expected.mnemonicSeed);
    assertEq(strength, expected.mnemonicStrength);
  }

  function testFuzzBurnDoesNotRestoreMintAllowance(uint8 batch, uint8 index) public {
    configureMint(token, ENTROPY);
    token.setBurnActive(true);
    uint256 first = uint256(batch) + 1;
    mint(token, first);
    vm.prank(MINTER);
    token.burn(uint256(index) % first);
    uint256 remaining = token.MAX_SUPPLY() - first;
    if (remaining > 0) mint(token, remaining);
    assertEq(token.totalSupply(), token.MAX_SUPPLY() - 1);
    uint256 price = token.PRICE();
    vm.deal(MINTER, price);
    vm.prank(MINTER);
    vm.expectRevert("Exceeds token supply");
    token.safeMint{value: price}(1);
  }

  function testFuzzRoyaltyCap(uint96 fee, uint128 salePrice) public {
    if (fee > 1000) {
      vm.expectRevert("Royalty too high");
      token.setDefaultRoyalty(OTHER, fee);
    } else {
      token.setDefaultRoyalty(OTHER, fee);
      (address receiver, uint256 royalty) = token.royaltyInfo(0, salePrice);
      assertEq(receiver, OTHER);
      assertEq(royalty, uint256(salePrice) * fee / 10_000);
    }
  }
}
