// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {TestBase} from "forge-std/Base.sol";
import {BiscuitToken} from "../../../contracts/BiscuitToken.sol";
import {IBiscuitToken} from "../../../contracts/interfaces/IBiscuitToken.sol";

/// @dev The handler owns the sale. A single buyer burns the oldest live token first.
contract BiscuitTokenHandler is TestBase {
  BiscuitToken internal immutable token;
  address internal immutable buyer;
  bytes32 internal immutable entropy;

  uint256 public minted;
  uint256 public burned;
  bool public revealed;

  constructor(BiscuitToken token_, address buyer_, bytes32 entropy_) {
    token = token_;
    buyer = buyer_;
    entropy = entropy_;
  }

  function mint(uint8 batch) external {
    uint256 quantity = uint256(batch) + 1;
    uint256 value = quantity * token.PRICE();
    if (!token.isMintActive()) {
      vm.expectRevert("Biscuit Mint Not Active");
    } else if (minted + quantity > token.MAX_SUPPLY()) {
      vm.expectRevert("Exceeds token supply");
    } else {
      minted += quantity;
    }
    vm.prank(buyer);
    token.safeMint{value: value}(quantity);
  }

  function burn() external {
    if (burned == minted) return;
    vm.prank(buyer);
    token.burn(burned);
    ++burned;
  }

  function setMintActive(bool active) external {
    if (revealed && active) vm.expectRevert(IBiscuitToken.MintFinalized.selector);
    token.setMintActive(active);
  }

  function reveal() external {
    if (revealed) {
      vm.expectRevert(IBiscuitToken.EntropyAlreadyRevealed.selector);
    } else if (token.isMintActive()) {
      vm.expectRevert(IBiscuitToken.MintStillActive.selector);
    } else if (minted == 0) {
      vm.expectRevert(IBiscuitToken.NoTokensMinted.selector);
    } else {
      revealed = true;
    }
    token.revealEntropy(entropy);
  }
}
