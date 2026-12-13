// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {Base64} from "@openzeppelin/contracts/utils/Base64.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {BiscuitToken} from "../../contracts/BiscuitToken.sol";
import {BiscuitBuilder} from "../../contracts/BiscuitBuilder.sol";
import {BiscuitFont} from "../../contracts/BiscuitFont.sol";
import {MockMnemonic} from "../../contracts/test/MockMnemonic.sol";

abstract contract BiscuitTestBase is Test {
  address internal constant OTHER = address(0xCAFE);

  address internal constant MINTER = address(0xB0B);
  address internal constant RECEIVER = address(0xFEE);
  bytes32 internal constant ENTROPY = keccak256("Biscuit test collection");

  receive() external payable {}

  function configureMint(BiscuitToken token, bytes32 entropy) internal {
    token.lockBuilder();
    token.setEntropyCommitment(token.computeEntropyCommitment(entropy));
    token.lockEntropyCommitment();
    token.setMintActive(true);
  }

  function mint(BiscuitToken token, uint256 quantity) internal {
    uint256 payment = token.PRICE() * quantity;
    vm.deal(MINTER, payment);
    vm.prank(MINTER);
    token.safeMint{value: payment}(quantity);
  }

  function expectNonOwner() internal {
    vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, OTHER));
    vm.prank(OTHER);
  }

  function deployFont() internal returns (BiscuitFont font) {
    font = new BiscuitFont(address(this));
    font.addLetters("ABC");
    font.addDigits("DEF");
    font.lockFontData();
  }

  function deployMnemonic() internal returns (MockMnemonic) {
    string[] memory words = new string[](3);
    words[0] = "alpha";
    words[1] = "beta";
    words[2] = "gamma";
    return new MockMnemonic(words);
  }

  function deployBuilder() internal returns (BiscuitBuilder builder) {
    builder = new BiscuitBuilder(address(this), deployFont(), deployMnemonic());
    builder.lockFont();
    builder.lockMnemonic();
  }

  function assertRendering(
    string memory uri,
    string memory name,
    string memory image,
    string memory svg
  ) internal pure {
    string[] memory parts = vm.split(uri, ",");
    assertEq(parts.length, 2);
    assertEq(parts[0], "data:application/json;base64");
    string memory json = string(Base64.decode(parts[1]));
    assertEq(vm.parseJsonString(json, ".name"), name);
    assertEq(vm.parseJsonString(json, ".image"), string.concat("data:image/svg+xml;base64,", image));
    assertEq(image, vm.toBase64(svg));
    assertTrue(vm.contains(svg, "alpha"));
    assertTrue(vm.contains(svg, "beta"));
  }
}
