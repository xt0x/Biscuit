// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {BiscuitBuilder} from "../../contracts/BiscuitBuilder.sol";
import {BiscuitFont} from "../../contracts/BiscuitFont.sol";
import {BiscuitToken} from "../../contracts/BiscuitToken.sol";
import {IBiscuitBuilder} from "../../contracts/interfaces/IBiscuitBuilder.sol";
import {IBiscuitFont} from "../../contracts/interfaces/IBiscuitFont.sol";
import {MockMnemonic} from "../mocks/MockMnemonic.sol";
import {BiscuitTestBase} from "../helpers/BiscuitTestBase.sol";

contract BiscuitStackTest is BiscuitTestBase {
  function testReplaceDependenciesThenMintRevealRenderAndBurn() public {
    BiscuitFont font = deployFont();
    MockMnemonic mnemonic = deployMnemonic();
    BiscuitBuilder original = new BiscuitBuilder(address(this), font, mnemonic);
    string[] memory words = new string[](3);
    words[0] = "delta";
    words[1] = "epsilon";
    words[2] = "zeta";
    original.setFont(deployFont());
    original.setMnemonic(new MockMnemonic(words));
    IBiscuitBuilder.Seed memory seed = original.generateSeed(1);
    assertTrue(vm.contains(original.svg(seed), ">delta</text>"));
    assertEq(original.generateSVGImage(seed), vm.toBase64(original.svg(seed)));
    assertTrue(vm.contains(original.tokenURI(7, seed), "data:application/json;base64,"));
    original.lockFont();
    original.lockMnemonic();

    BiscuitToken token = new BiscuitToken(address(this), RECEIVER, 500, original);
    assertFalse(token.isMintActive());
    assertFalse(token.isBurnActive());
    assertFalse(token.isBuilderLocked());
    BiscuitBuilder finalBuilder = new BiscuitBuilder(address(this), font, mnemonic);
    finalBuilder.lockFont();
    finalBuilder.lockMnemonic();
    token.setBuilder(finalBuilder);
    configureMint(token, ENTROPY);
    token.setBurnActive(true);
    mint(token, 1);
    token.setMintActive(false);
    token.revealEntropy(ENTROPY);

    string memory svg = token.svg(0);
    assertRendering(token.tokenURI(0), "Biscuit #0", token.generateSVGImage(0), svg);
    vm.expectRevert(IBiscuitFont.FontDataIsLocked.selector);
    font.addLetters("mutation");
    assertEq(token.svg(0), svg);

    vm.prank(MINTER);
    token.burn(0);
    token.setDefaultRoyalty(RECEIVER, 250);
    assertTrue(token.supportsInterface(0x80ac58cd));
    assertEq(address(token).balance, token.PRICE());
    token.withdraw();
    assertEq(address(token).balance, 0);
  }
}
