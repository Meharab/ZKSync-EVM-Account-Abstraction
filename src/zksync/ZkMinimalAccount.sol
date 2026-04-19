// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IAccount} from "lib/foundry-era-contracts/src/system-contracts/contracts/interfaces/IAccount.sol";
// The Transaction struct is defined within or alongside system contract interfaces.
// For direct use as per IAccount, ensure the path correctly resolves to its definition.
// The video lesson points to the struct being available via an import like this:
import {Transaction} from "lib/foundry-era-contracts/src/system-contracts/contracts/libraries/MemoryTransactionHelper.sol";

/**
 * Lifecycle of a type 113 (0x71) transaction
 *
 * Phase 1 Validation
 *  1. The user sends the transaction to the "zkSync API client" (sort of a "light node")
 *  2. The zkSync API client checks to see the nonce is unique by querying the NonceHolder system contract
 *  3. The zkSync API client calls validateTransaction, which MUST update the nonce
 *  4. The zkSync API client checks the nonce is updated
 *  5. The zkSync API client calls payForTransaction, or prepareForPaymaster &
 *     validateAndPayForPaymasterTransaction
 *  6. The zkSync API client verifies that the bootloader gets paid
 *
 * Phase 2 Execution
 *  7. The zkSync API client passes the validated transaction to the main node / sequencer (as of today, they are
 *     the same)
 *  8. The main node calls executeTransaction
 *  9. If a paymaster was used, the postTransaction is called
 */
contract ZkMinimalAccount is IAccount {
    // Magic value to be returned by validateTransaction on success
    // bytes4(keccak256("isValidSignature(bytes32,bytes)")
    // bytes4 constant PT_MAGIC_VALUE = 0x1626ba7e; // Example, actual value might differ based on system specifics

    // TODO: Implement owner state variable and constructor

    function validateTransaction(
        bytes32 _txHash,
        bytes32 _suggestedSignedHash,
        Transaction calldata _transaction
    ) external payable override returns (bytes4 magic) {
        // TODO: Actual validation logic
        // For now, returning a placeholder or the expected magic value if known
        // This function must return IAccount.validateTransaction.selector or similar magic bytes on success
        // For zkSync Era, the magic value returned by validateTransaction on success is `IAccount.validateTransaction.selector`.
        // However, in ERC-4337 context, it's often related to EIP-1271.
        // For native AA, the system expects a specific magic value.
        // For simplicity, let's assume a successful validation will be implemented later.
        // The IAccount interface defines the magic as:
        // bytes4 constant ACCOUNT_VALIDATION_SUCCESS_MAGIC = 0x56495AA4; // bytes4(keccak256("AA_VALIDATION_SUCCESS_MAGIC"))
        // However, the actual success return for `validateTransaction` is `IAccount(this).validateTransaction.selector`
        // As per system contracts, it's often:
        // `return _SUCCESS_MAGIC;` where `bytes4 constant _SUCCESS_MAGIC = 0x56495AA4;` (System Contract V1.3.0 and later)
        // Or, more accurately from IAccount interface:
        // return 0x56495AA4; // Placeholder for actual success magic from IAccount
        revert("Not implemented"); // Placeholder
        // Core validation logic resides here.
        // This includes verifying signatures against the account's defined scheme
        // and, critically, incrementing the account's nonce by interacting
        // with the NonceHolder system contract.
        // Must return a specific magic value upon successful validation.
    }

    function executeTransaction(
        bytes32 _txHash,
        bytes32 _suggestedSignedHash,
        Transaction calldata _transaction
    ) external payable override {
        // TODO: Actual execution logic
        revert("Not implemented"); // Placeholder
        // This function contains the logic for the transaction's actual payload.
        // For example, making a call to another contract, transferring assets,
        // or any other state-changing operation the account intends to perform.
    }

    function executeTransactionFromOutside(Transaction calldata _transaction) external payable override {
        // TODO: Actual execution logic for transactions initiated from outside
        revert("Not implemented"); // Placeholder
        // Enables an external EOA or contract to submit a pre-signed transaction
        // for this account. The caller (msg.sender of this function) pays the gas.
        // Internal logic must rigorously verify the signature and nonce of the
        // wrapped '_transaction' against the account's rules.
    }

    function payForTransaction(
        bytes32 _txHash,
        bytes32 _suggestedSignedHash,
        Transaction calldata _transaction
    ) external payable override {
        // TODO: Logic for paying for the transaction, if not using a paymaster
        revert("Not implemented"); // Placeholder
        // Implements the logic for the account to pay its own transaction fees.
        // This might involve checking balances and transferring the required
        // fee amount to the Bootloader.
    }

    function prepareForPaymaster(
        bytes32 _txHash,
        bytes32 _suggestedSignedHash,
        Transaction calldata _transaction
    ) external payable override {
        // TODO: Logic for preparing the transaction for a paymaster
        revert("Not implemented"); // Placeholder
        // Contains logic to prepare for a paymaster to sponsor the transaction.
        // This could involve approving the paymaster to spend tokens or
        // performing other checks required by the paymaster's policy.
    }

    // TODO: Implement fallback/receive functions if needed for ETH transfers
}