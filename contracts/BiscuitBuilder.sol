// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IBiscuitBuilder} from "./interfaces/IBiscuitBuilder.sol";
import {IBiscuitFont} from "./interfaces/IBiscuitFont.sol";
import {IMnemonic} from "./interfaces/IMnemonic.sol";
import {Base64} from "@openzeppelin/contracts/utils/Base64.sol";
import {BiscuitMetadata} from "./libraries/BiscuitMetadata.sol";
import {BiscuitRenderer} from "./libraries/BiscuitRenderer.sol";
import {Utils} from "./libraries/Utils.sol";

/// @title BiscuitBuilder
contract BiscuitBuilder is Ownable, IBiscuitBuilder {
  /// @notice BiscuitFont contract instance
  IBiscuitFont public font;

  /// @notice Mnemonic contract instance
  IMnemonic public mnemonic;

  /// @notice Access modifier for font function
  bool public override isFontLocked;

  /// @notice Access modifier for mnemonic function
  bool public override isMnemonicLocked;

  /**
   * @notice Require that the seeder has not been locked.
   */
  modifier whenFontNotLocked() {
    require(!isFontLocked, "Font is locked");
    _;
  }

  /**
   * @notice Require that the seeder has not been locked.
   */
  modifier whenMnemonicNotLocked() {
    require(!isMnemonicLocked, "Mnemonic is locked");
    _;
  }

  constructor(address initialOwner, IBiscuitFont _font, IMnemonic _mnemonic) Ownable(initialOwner) {
    _setFont(_font);
    _setMnemonic(_mnemonic);
  }

  /**
   * @notice Set the font.
   * @dev This function can only be called by the owner.
   */
  function setFont(IBiscuitFont _font) external onlyOwner whenFontNotLocked {
    address oldFont = address(font);
    _setFont(_font);

    emit SetFontUpdated(oldFont, address(_font));
  }

  /**
   * @notice Lock the builder.
   * @dev This cannot be reversed and is only callable by the owner when not locked.
   */
  function lockFont() external onlyOwner whenFontNotLocked {
    if (!font.isFontDataLocked()) revert FontDataNotLocked();
    isFontLocked = true;

    emit FontLocked();
  }

  /**
   * @notice Set the Mnemonic.
   * @dev This function can only be called by the owner.
   */
  function setMnemonic(IMnemonic _mnemonic) external onlyOwner whenMnemonicNotLocked {
    address oldMnemonic = address(mnemonic);
    _setMnemonic(_mnemonic);

    emit SetMnemonicUpdated(oldMnemonic, address(_mnemonic));
  }

  /**
   * @notice Lock the builder.
   * @dev This cannot be reversed and is only callable by the owner when not locked.
   */
  function lockMnemonic() external onlyOwner whenMnemonicNotLocked {
    if (!mnemonic.isSetWordListLocked() || !mnemonic.isWordListComplete()) {
      revert MnemonicDataNotLocked();
    }
    isMnemonicLocked = true;

    emit MnemonicLocked();
  }

  /**
   * @notice Given a token ID and seed, construct a token URI for a Biscuit token.
   * @dev The returned value may be a base64 encoded data URI or an API URL.
   */
  function tokenURI(
    uint256 tokenId,
    Seed calldata seed
  ) external view override returns (string memory) {
    return BiscuitMetadata.tokenURI(tokenId, generateSVGParams(seed));
  }

  /**
   * @notice Given a seed, construct a base64 encoded SVG image.
   */
  function generateSVGImage(Seed calldata seed) external view override returns (string memory) {
    return BiscuitMetadata.generateSVGImage(generateSVGParams(seed));
  }

  /**
   * @notice Given a seed, Get raw svg
   */
  function svg(Seed calldata seed) external view override returns (string memory) {
    return BiscuitRenderer._generateSVG(generateSVGParams(seed));
  }

  /**
   * @notice Generates parameters necessary for SVG rendering.
   */
  function generateSVGParams(
    Seed calldata seed
  ) internal view returns (BiscuitRenderer.SVGParams memory) {
    return
      BiscuitRenderer.SVGParams({
        letters: bytes(Base64.encode(font.letters())),
        digits: bytes(Base64.encode(font.digits())),
        mnemonic: mnemonic.generateMnemonic(seed.mnemonicStrength, seed.mnemonicSeed)
      });
  }

  /**
   * @notice Validate and update the font contract reference.
   */
  function _setFont(IBiscuitFont _font) internal {
    if (address(_font).code.length == 0) revert InvalidFontContract(address(_font));
    font = _font;
  }

  /**
   * @notice Validate and update the mnemonic contract reference.
   */
  function _setMnemonic(IMnemonic _mnemonic) internal {
    if (address(_mnemonic).code.length == 0) {
      revert InvalidMnemonicContract(address(_mnemonic));
    }
    mnemonic = _mnemonic;
  }

  /**
   * @notice Generate a deterministic preview seed for backwards compatibility.
   * @dev Minting uses generateSeedFromEntropy with committed collection entropy.
   */
  function generateSeed(uint256 tokenId) external pure override returns (Seed memory) {
    return _generateSeed(tokenId, bytes32(0));
  }

  /**
   * @notice Generate a seed from entropy committed before the mint starts.
   */
  function generateSeedFromEntropy(
    uint256 tokenId,
    bytes32 entropy
  ) external pure override returns (Seed memory) {
    return _generateSeed(tokenId, entropy);
  }

  /**
   * @notice Derive a deterministic seed from a token ID and collection entropy.
   */
  function _generateSeed(uint256 tokenId, bytes32 entropy) internal pure returns (Seed memory) {
    uint256 randomness = uint256(keccak256(abi.encode(entropy, tokenId)));
    uint256 strengthIndex = 8;

    return
      Seed({
        mnemonicSeed: keccak256(abi.encode(randomness)),
        mnemonicStrength: (Utils.random(randomness, strengthIndex) + 1) << 5 // Must be a multiple of 32 from 32 to 256
      });
  }
}
