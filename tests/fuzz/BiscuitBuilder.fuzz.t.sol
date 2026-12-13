// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {BiscuitBuilder} from "../../contracts/BiscuitBuilder.sol";
import {IBiscuitBuilder} from "../../contracts/interfaces/IBiscuitBuilder.sol";
import {BiscuitTestBase} from "../helpers/BiscuitTestBase.sol";

contract BiscuitBuilderFuzzTest is BiscuitTestBase {
  BiscuitBuilder internal builder;

  function setUp() public {
    builder = deployBuilder();
  }

  function testFuzzDeterministicSeed(uint256 tokenId, bytes32 entropy) public view {
    IBiscuitBuilder.Seed memory seed = builder.generateSeedFromEntropy(tokenId, entropy);
    IBiscuitBuilder.Seed memory repeated = builder.generateSeedFromEntropy(tokenId, entropy);
    assertEq(seed.mnemonicSeed, repeated.mnemonicSeed);
    assertEq(seed.mnemonicStrength, repeated.mnemonicStrength);
    assertGe(seed.mnemonicStrength, 32);
    assertLe(seed.mnemonicStrength, 256);
    assertEq(seed.mnemonicStrength % 32, 0);
    assertNotEq(
      seed.mnemonicSeed, builder.generateSeedFromEntropy(tokenId ^ 1, entropy).mnemonicSeed
    );
  }
}
