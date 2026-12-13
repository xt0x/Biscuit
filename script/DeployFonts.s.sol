// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Script} from "forge-std/Script.sol";
import {BiscuitFont} from "../contracts/BiscuitFont.sol";

abstract contract FontSetup is Script {
  function _configureFont() internal returns (BiscuitFont font) {
    bytes[] memory letters = _loadPages(
      vm.envOr("BISCUIT_LETTERS_PATH", string("assets/fonts/caveat/Caveat-Bold.subset.chunks.json"))
    );
    bytes[] memory digits = _loadPages(
      vm.envOr("BISCUIT_DIGITS_PATH", string("assets/fonts/inter/Inter.subset.chunks.json"))
    );
    address existing = vm.envOr("BISCUIT_FONT_ADDRESS", address(0));
    font = existing == address(0) ? new BiscuitFont(msg.sender) : BiscuitFont(existing);

    uint256 lettersDone = font.lettersCount();
    uint256 digitsDone = font.digitsCount();
    _checkPages(letters, lettersDone, font.letters());
    _checkPages(digits, digitsDone, font.digits());
    if (font.isFontDataLocked()) {
      require(
        lettersDone == letters.length && digitsDone == digits.length, "Incomplete locked font"
      );
      return font;
    }

    require(font.owner() == msg.sender, "Unexpected font owner");
    for (uint256 i = lettersDone; i < letters.length; ++i) font.addLetters(letters[i]);
    for (uint256 i = digitsDone; i < digits.length; ++i) font.addDigits(digits[i]);
    _checkPages(letters, letters.length, font.letters());
    _checkPages(digits, digits.length, font.digits());
    font.lockFontData();
  }

  function _loadPages(string memory path) private view returns (bytes[] memory pages) {
    string memory json = vm.readFile(path);
    pages = vm.parseJsonBytesArray(json, ".chunks");
    require(pages.length != 0, "Empty font");
    uint256 length;
    for (uint256 i; i < pages.length; ++i) {
      require(pages[i].length > 0 && pages[i].length < 24_576, "Invalid font page");
      length += pages[i].length;
    }
    require(length == vm.parseJsonUint(json, ".byteLength", length), "Wrong font length");
  }

  function _checkPages(bytes[] memory pages, uint256 count, bytes memory stored) private pure {
    require(count <= pages.length, "Unexpected extra font pages");
    bytes memory expected;
    for (uint256 i; i < count; ++i) expected = bytes.concat(expected, pages[i]);
    require(keccak256(stored) == keccak256(expected), "Existing font data differs");
  }
}

contract DeployFonts is FontSetup {
  function run() external returns (BiscuitFont font) {
    vm.startBroadcast(msg.sender);
    font = _configureFont();
    vm.stopBroadcast();
  }
}
