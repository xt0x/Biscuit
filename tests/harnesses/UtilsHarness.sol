// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Utils} from "../../contracts/libraries/Utils.sol";

contract UtilsHarness {
  function randomMax(uint256 input, uint256 max) external pure returns (uint256) {
    return Utils.random(input, max);
  }
}
