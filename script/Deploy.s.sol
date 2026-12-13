// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {BiscuitBuilder} from "../contracts/BiscuitBuilder.sol";
import {BiscuitFont} from "../contracts/BiscuitFont.sol";
import {BiscuitToken} from "../contracts/BiscuitToken.sol";
import {Mnemonic} from "../contracts/Mnemonic.sol";
import {FontSetup} from "./DeployFonts.s.sol";
import {WordListSetup} from "./SetupWordList.s.sol";

/// @notice Deploy the rendering stack. Mint stays disabled until the owner
/// configures a commitment for the deployed token address and chain.
contract Deploy is FontSetup, WordListSetup {
  function run()
    external
    returns (BiscuitFont font, Mnemonic mnemonic, BiscuitBuilder builder, BiscuitToken token)
  {
    address receiver = vm.envOr("BISCUIT_ROYALTY_RECEIVER", msg.sender);
    uint256 fee = vm.envOr("BISCUIT_ROYALTY_BPS", uint256(500));
    require(receiver != address(0) && fee <= 1000, "Invalid royalties");

    vm.startBroadcast(msg.sender);
    font = _configureFont();
    mnemonic = _configureWordList(WORD_COUNT);
    builder = new BiscuitBuilder(msg.sender, font, mnemonic);
    builder.lockFont();
    builder.lockMnemonic();
    token = new BiscuitToken(msg.sender, receiver, uint96(fee), builder);
    token.lockBuilder();
    vm.stopBroadcast();
  }
}
