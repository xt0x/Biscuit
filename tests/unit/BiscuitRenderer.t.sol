// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {BiscuitRenderer} from "../../contracts/libraries/BiscuitRenderer.sol";

contract BiscuitRendererTest is Test {
  function testGridDimensions() public pure {
    assertEq(vm.split(string(BiscuitRenderer._generatePathRow()), 'href="#path"').length - 1, 4);
    assertEq(vm.split(string(BiscuitRenderer._generatePathColumn()), 'href="#row"').length - 1, 6);
  }

  function testFirstAndLastSlots() public pure {
    string[] memory words = new string[](24);
    words[0] = "first";
    words[23] = "last";
    string memory art = string(BiscuitRenderer._generateArt(words));
    assertEq(vm.split(art, 'class="index"').length - 1, 24);
    assertTrue(vm.contains(art, 'x="8" y="2">first</text>'));
    assertTrue(vm.contains(art, 'x="338" y="122">last</text>'));
  }
}
