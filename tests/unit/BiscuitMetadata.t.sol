// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {BiscuitMetadata} from "../../contracts/libraries/BiscuitMetadata.sol";

contract BiscuitMetadataTest is Test {
  function testTraitJSON() public pure {
    assertEq(string(BiscuitMetadata.trait("FOO", "bar")), '{"trait_type": "FOO","value": "bar"}');
  }

  function testUnusedSlotsAndWordCount() public pure {
    string[] memory words = new string[](2);
    words[0] = "alpha";
    words[1] = "beta";
    string memory json = string.concat("[", string(BiscuitMetadata.attributes(words)), "]");
    assertEq(vm.parseJsonString(json, "$[0].value"), "alpha");
    assertEq(vm.parseJsonString(json, "$[1].value"), "beta");
    assertEq(vm.parseJsonString(json, "$[2].value"), "N/A");
    assertEq(vm.parseJsonString(json, "$[23].value"), "N/A");
    assertEq(vm.parseJsonString(json, "$[24].trait_type"), "WORDS");
    assertEq(vm.parseJsonString(json, "$[24].value"), "2");
  }
}
