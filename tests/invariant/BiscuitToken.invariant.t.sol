// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {BiscuitToken} from "../../contracts/BiscuitToken.sol";
import {BiscuitTestBase} from "../helpers/BiscuitTestBase.sol";
import {BiscuitTokenHandler} from "./handlers/BiscuitTokenHandler.sol";

contract BiscuitTokenInvariantTest is BiscuitTestBase {
  BiscuitToken internal token;
  BiscuitTokenHandler internal handler;

  function setUp() public {
    token = new BiscuitToken(address(this), RECEIVER, 500, deployBuilder());
    configureMint(token, ENTROPY);
    token.setBurnActive(true);
    handler = new BiscuitTokenHandler(token, MINTER, ENTROPY);
    token.transferOwnership(address(handler));
    vm.deal(MINTER, 100 ether);
    targetContract(address(handler));
  }

  function invariantLifetimeSupplyAndProceeds() public view {
    uint256 minted = handler.minted();
    assertLe(minted, token.MAX_SUPPLY());
    assertEq(token.totalSupply(), minted - handler.burned());
    assertEq(token.balanceOf(MINTER), token.totalSupply());
    assertEq(address(token).balance, minted * token.PRICE());
  }

  function invariantRevealIsFinalAndSeedsStayHiddenUntilReveal() public view {
    assertTrue(token.isBuilderLocked());
    assertTrue(token.isEntropyCommitmentLocked());
    assertEq(token.entropyCommitment(), token.computeEntropyCommitment(ENTROPY));
    assertEq(token.isEntropyRevealed(), handler.revealed());
    (bytes32 seed, uint256 strength) = token.seeds(0);
    if (handler.revealed()) {
      assertGt(handler.minted(), 0);
      assertFalse(token.isMintActive());
      assertEq(token.collectionEntropy(), ENTROPY);
      assertGt(strength, 0);
    } else {
      assertEq(token.collectionEntropy(), bytes32(0));
      assertEq(seed, bytes32(0));
      assertEq(strength, 0);
    }
  }
}
