// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ERC2981} from "@openzeppelin/contracts/token/common/ERC2981.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IBiscuitBuilder} from "./interfaces/IBiscuitBuilder.sol";
import {IBiscuitToken} from "./interfaces/IBiscuitToken.sol";
import {ERC721A} from "erc721a/contracts/ERC721A.sol";

/// @title BiscuitToken
contract BiscuitToken is IBiscuitToken, ERC721A, Ownable, ReentrancyGuard, ERC2981 {
  /// @notice BiscuitBuilder contract instance
  IBiscuitBuilder public builder;

  /// @notice Max supply
  uint256 public constant MAX_SUPPLY = 256;

  /// @notice Mint price
  uint256 public constant PRICE = 0.01 ether;

  /// @notice Maximum default royalty in basis points (10%).
  uint96 private constant _MAX_ROYALTY_FEE = 1000;

  /// @notice Access modifier for mint function
  bool public isMintActive;

  /// @notice Access modifier for burn function
  bool public isBurnActive;

  /// @notice Access modifier for builder function
  bool public isBuilderLocked;

  /// @notice Commitment to collection entropy, fixed before minting starts.
  bytes32 public entropyCommitment;

  /// @notice Collection entropy disclosed after minting ends.
  bytes32 public collectionEntropy;

  /// @notice Whether the entropy commitment is permanently fixed.
  bool public isEntropyCommitmentLocked;

  /// @notice Whether the collection entropy has been disclosed.
  bool public isEntropyRevealed;

  /**
   * @notice Require that the seeder has not been locked.
   */
  modifier whenBuilderNotLocked() {
    require(!isBuilderLocked, "Builder is locked");
    _;
  }

  constructor(address initialOwner, address receiver, uint96 feeNumerator, IBiscuitBuilder _builder)
    ERC721A("Biscuit", "BISCUIT")
    Ownable(initialOwner)
  {
    _setDefaultRoyaltyChecked(receiver, feeNumerator);
    _setBuilder(_builder);
  }

  /**
   * @notice Set the builder.
   * @dev This function can only be called by the owner.
   */
  function setBuilder(IBiscuitBuilder _builder) external onlyOwner whenBuilderNotLocked {
    address oldBuilder = address(builder);
    _setBuilder(_builder);

    emit BuilderUpdated(oldBuilder, address(_builder));
  }

  /**
   * @notice Lock the builder.
   * @dev This cannot be reversed and is only callable by the owner when not locked.
   */
  function lockBuilder() external onlyOwner whenBuilderNotLocked {
    if (!builder.isFontLocked() || !builder.isMnemonicLocked()) {
      revert BuilderDependenciesNotLocked();
    }
    isBuilderLocked = true;

    emit BuilderLocked();
  }

  /**
   * @notice Domain-separated commitment for a collection entropy value.
   */
  function computeEntropyCommitment(bytes32 entropy) public view returns (bytes32) {
    return keccak256(abi.encode(entropy, address(this), block.chainid));
  }

  /**
   * @notice Configure the entropy commitment before any token has been minted.
   */
  function setEntropyCommitment(bytes32 commitment) external onlyOwner {
    if (isEntropyCommitmentLocked) revert EntropyCommitmentAlreadyLocked();
    if (_totalMinted() != 0) revert MintAlreadyStarted();
    if (commitment == bytes32(0)) revert EmptyEntropyCommitment();

    bytes32 previousCommitment = entropyCommitment;
    entropyCommitment = commitment;

    emit EntropyCommitmentUpdated(previousCommitment, commitment);
  }

  /**
   * @notice Permanently freeze the entropy commitment before minting starts.
   */
  function lockEntropyCommitment() external onlyOwner {
    if (isEntropyCommitmentLocked) revert EntropyCommitmentAlreadyLocked();
    if (entropyCommitment == bytes32(0)) revert EmptyEntropyCommitment();
    isEntropyCommitmentLocked = true;

    emit EntropyCommitmentLocked(entropyCommitment);
  }

  /**
   * @notice Reveal committed entropy after the mint has been permanently stopped.
   * @dev Anyone holding the preimage may reveal it; the commitment authenticates the value.
   */
  function revealEntropy(bytes32 entropy) external {
    if (!isEntropyCommitmentLocked) revert EntropyCommitmentNotLocked();
    if (isEntropyRevealed) revert EntropyAlreadyRevealed();
    if (isMintActive) revert MintStillActive();
    if (_totalMinted() == 0) revert NoTokensMinted();
    if (computeEntropyCommitment(entropy) != entropyCommitment) {
      revert InvalidEntropyReveal();
    }

    collectionEntropy = entropy;
    isEntropyRevealed = true;

    emit EntropyRevealed(entropy);
  }

  /**
   * @notice Securely mint the specified quantity of tokens.
   * @dev To counter reentry attacks, use ReentrancyGuard to protect
   * against malicious duplicate calls.
   * @param quantity The number of tokens to mint.
   */
  function safeMint(uint256 quantity) external payable nonReentrant {
    require(isMintActive, "Biscuit Mint Not Active");
    require(_totalMinted() + quantity <= MAX_SUPPLY, "Exceeds token supply");
    require(PRICE * quantity == msg.value, "Insufficient ETH");

    _safeMint(msg.sender, quantity);
  }

  /**
   * @notice Mint active status updated.
   * @dev This function can only be called by the owner.
   */
  function setMintActive(bool _val) external onlyOwner {
    if (_val) {
      if (!isBuilderLocked) revert BuilderNotLocked();
      if (!isEntropyCommitmentLocked) revert EntropyCommitmentNotLocked();
      if (isEntropyRevealed) revert MintFinalized();
    }
    isMintActive = _val;
  }

  /**
   * @notice Burn active status updated.
   * @dev This function can only be called by the owner.
   */
  function setBurnActive(bool _val) external onlyOwner {
    isBurnActive = _val;
  }

  /**
   * @notice Burn a token.
   */
  function burn(uint256 tokenId) external {
    require(isBurnActive, "Burning is not active");
    _burn(tokenId, true);

    emit BiscuitBurned(tokenId);
  }

  /**
   * @notice Return the token URI metadata for a given token.
   */
  function tokenURI(uint256 tokenId) public view override returns (string memory) {
    require(_exists(tokenId), "URI query for nonexistent token");
    return builder.tokenURI(tokenId, _seedForToken(tokenId));
  }

  /**
   * @notice Render the base64-encoded SVG image for the specified token.
   */
  function generateSVGImage(uint256 tokenId) public view returns (string memory) {
    require(_exists(tokenId), "URI query for nonexistent token");
    return builder.generateSVGImage(_seedForToken(tokenId));
  }

  /**
   * @notice Render the SVG for a given token.
   */
  function svg(uint256 tokenId) public view returns (string memory) {
    require(_exists(tokenId), "URI query for nonexistent token");
    return builder.svg(_seedForToken(tokenId));
  }

  /**
   * @notice Return the revealed seed for a minted token.
   * @dev Preserves the ABI of the former public seeds mapping.
   */
  function seeds(uint256 tokenId)
    public
    view
    returns (bytes32 mnemonicSeed, uint256 mnemonicStrength)
  {
    if (!isEntropyRevealed || tokenId >= _totalMinted()) return (bytes32(0), 0);

    IBiscuitBuilder.Seed memory seed = _seedForToken(tokenId);
    return (seed.mnemonicSeed, seed.mnemonicStrength);
  }

  /**
   * @notice Derive the immutable seed for a token after collection reveal.
   */
  function _seedForToken(uint256 tokenId) internal view returns (IBiscuitBuilder.Seed memory) {
    if (!isEntropyRevealed) revert EntropyNotRevealed();
    bytes32 tokenEntropy =
      keccak256(abi.encode(collectionEntropy, address(this), block.chainid, tokenId));
    return builder.generateSeedFromEntropy(tokenId, tokenEntropy);
  }

  /**
   * @notice Reset default royalties.
   * @dev This function can only be called by the owner.
   * @param receiver New royalty recipient address.
   * @param feeNumerator feeNumerator Percentage of royalties (n/10000).
   */
  function setDefaultRoyalty(address receiver, uint96 feeNumerator) public onlyOwner {
    _setDefaultRoyaltyChecked(receiver, feeNumerator);

    emit DefaultRoyaltySet(receiver, feeNumerator);
  }

  /**
   * @notice Validate and set the default royalty configuration.
   */
  function _setDefaultRoyaltyChecked(address receiver, uint96 feeNumerator) internal {
    require(feeNumerator <= _MAX_ROYALTY_FEE, "Royalty too high");
    _setDefaultRoyalty(receiver, feeNumerator);
  }

  /**
   * @notice Validate and update the metadata builder reference.
   */
  function _setBuilder(IBiscuitBuilder _builder) internal {
    if (address(_builder).code.length == 0) {
      revert InvalidBuilderContract(address(_builder));
    }
    builder = _builder;
  }

  /**
   * @notice Interface support determination.
   */
  function supportsInterface(bytes4 interfaceId)
    public
    view
    virtual
    override(ERC721A, ERC2981)
    returns (bool)
  {
    return ERC721A.supportsInterface(interfaceId) || ERC2981.supportsInterface(interfaceId);
  }

  /**
   * @notice Withdraw ether from the contract.
   * @dev This function can only be called by the owner.
   */
  function withdraw() external onlyOwner nonReentrant {
    uint256 balance = address(this).balance;
    require(balance > 0, "No ether left to withdraw");
    // send ETH to msg.sender
    (bool success,) = (msg.sender).call{value: balance}("");
    require(success, "Transfer failed.");
  }
}
