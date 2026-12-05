// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.28;

interface IBiscuitToken {
  error InvalidBuilderContract(address builder);

  error BuilderDependenciesNotLocked();

  error BuilderNotLocked();

  error EmptyEntropyCommitment();

  error EntropyCommitmentAlreadyLocked();

  error EntropyCommitmentNotLocked();

  error EntropyAlreadyRevealed();

  error EntropyNotRevealed();

  error InvalidEntropyReveal();

  error MintAlreadyStarted();

  error MintFinalized();

  error MintStillActive();

  error NoTokensMinted();

  event BuilderUpdated(address, address builder);

  event BuilderLocked();

  event BiscuitBurned(uint256);

  event DefaultRoyaltySet(address, uint96);

  event EntropyCommitmentUpdated(bytes32 previousCommitment, bytes32 newCommitment);

  event EntropyCommitmentLocked(bytes32 indexed commitment);

  event EntropyRevealed(bytes32 entropy);
}
