// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

// zksync era
import {
    IAccount, 
    ACCOUNT_VALIDATION_SUCCESS_MAGIC
} from "lib/foundry-era-contracts/src/system-contracts/contracts/interfaces/IAccount.sol";
// The Transaction struct is defined within or alongside system contract interfaces.
// For direct use as per IAccount, ensure the path correctly resolves to its definition.
// The video lesson points to the struct being available via an import like this:
import {
    Transaction, 
    MemoryTransactionHelper
} from "lib/foundry-era-contracts/src/system-contracts/contracts/libraries/MemoryTransactionHelper.sol";
import {IAccount} from "lib/foundry-era-contracts/src/system-contracts/contracts/interfaces/IAccount.sol";
import {SystemContractsCaller} from "lib/foundry-era-contracts/src/system-contracts/contracts/libraries/SystemContractsCaller.sol";
import {
    NONCE_HOLDER_SYSTEM_CONTRACT, 
    BOOTLOADER_FORMAL_ADDRESS, 
    DEPLOYER_SYSTEM_CONTRACT
} from "lib/foundry-era-contracts/src/system-contracts/contracts/Constants.sol";
import {INonceHolder} from "lib/foundry-era-contracts/src/system-contracts/contracts/interfaces/INonceHolder.sol";
// oz
import {Utils} from "lib/foundry-era-contracts/src/system-contracts/contracts/libraries/Utils.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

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
contract ZkMinimalAccount is IAccount, Ownable {
    // Magic value to be returned by validateTransaction on success
    // bytes4(keccak256("isValidSignature(bytes32,bytes)")
    // bytes4 constant PT_MAGIC_VALUE = 0x1626ba7e; // Example, actual value might differ based on system specifics

    // Implement owner state variable and constructor
    using MemoryTransactionHelper for Transaction;

    error ZkMinimalAccount__NotEnoughBalance();
    error ZkMinimalAccount__NotFromBootloader();
    error ZkMinimalAccount_ExecutionFailed(); // Define custom error for execution failure
    error ZkMinimalAccount_NotFromBootloaderOrOwner(); // Define custom error for authorization failure
    error ZkMinimalAccount__FailedToPay();
    error ZkMinimalAccount_InvalidSignature();

    modifier requireFromBootloader() {
        if (msg.sender != BOOTLOADER_FORMAL_ADDRESS) { // Check caller
            revert ZkMinimalAccount__NotFromBootloader(); // Custom error
        }
        _; // Proceed if check passes
    }

    // typically returning the address of the account owner.
    modifier requireFromBootloaderOrOwner() {
        // Allow calls only from the official Bootloader address or the account's owner.
        if (msg.sender != BOOTLOADER_FORMAL_ADDRESS && msg.sender != owner()) {
            revert ZkMinimalAccount_NotFromBootloaderOrOwner();
        }
        _; // Proceed with function execution if the check passes
    }

    constructor() Ownable(msg.sender) {}

    // Implement fallback/receive functions if needed for ETH transfers
    receive() external payable {}

    ////////////////////////
    // EXTERNAL FUNCTIONS //
    ////////////////////////
    function validateTransaction(
        bytes32 /*_txHash*/,
        bytes32 /*_suggestedSignedHash*/,
        Transaction memory _transaction
    ) external payable override requireFromBootloader returns (bytes4 magic) {
        // Actual validation logic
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
        // revert("Not implemented"); // Placeholder
        // Core validation logic resides here.
        // This includes verifying signatures against the account's defined scheme
        // and, critically, incrementing the account's nonce by interacting
        // with the NonceHolder system contract.
        // Must return a specific magic value upon successful validation.
        // Inside validateTransaction, after owner and fund checks
        // _transaction is the IAccount.Transaction struct passed to validateTransaction
        
        // This is the simulation: it gets replaced by a system call at compile time
        // when --system-mode=true is used.
        // Call nonceholder
        // increment nonce
        // call(x, y, z) -> system contract call
        // SystemContractsCaller.systemCallWithPropagatedRevert(
        //     uint32(gasleft()), // gasLimit: Pass remaining gas for the system call
        //     address(NONCE_HOLDER_SYSTEM_CONTRACT), // to: The NonceHolder system contract address
        //     0, // value: No ETH value is sent for this particular system call
        //     abi.encodeCall(INonceHolder.incrementMinNonceIfEquals, (_transaction.nonce)) // data: Encoded call to NonceHolder.incrementMinNonceIfEquals with the expected current nonce
        // );

        // // Check for fee to pay
        // uint256 totalRequiredBalance = _transaction.totalRequiredBalance(); // Uses MemoryTransactionHelper
        // if (totalRequiredBalance > address(this).balance) {
        //     revert ZkMinimalAccount__NotEnoughBalance(); // Custom error
        // }

        // // Check the signature
        // bytes32 txHash = _transaction.encodeHash(); // Get the hash based on tx type (helper)
        
        // // Note: The step MessageHashUtils.toEthSignedMessageHash(txHash) is NOT needed here
        // // for zkSync AA transactions using the standard EIP-712 flow as _transaction.encodeHash()
        // // already produces the EIP-712 compliant hash.
        
        // address signer = ECDSA.recover(txHash, _transaction.signature); // Recover signer directly from txHash
        // bool isValidSigner = signer == owner(); // Check if signer is the contract owner

        // //bytes4 magic;
        // if (isValidSigner) {
        //     magic = ACCOUNT_VALIDATION_SUCCESS_MAGIC; // Magic value for success
        // } else {
        //     magic = bytes4(0); // Magic value for failure (equivalent to false)
        // }
        // return magic;
        return _validateTransaction(_transaction);
    }

    function executeTransaction(
        bytes32 /*_txHash*/,
        bytes32 /*_suggestedSignedHash*/,
        Transaction memory _transaction
    )
        external
        payable
        requireFromBootloaderOrOwner // Modifier applied here 
    {
        // // Actual execution logic
        // // revert("Not implemented"); // Placeholder
        // // This function contains the logic for the transaction's actual payload.
        // // For example, making a call to another contract, transferring assets,
        // // or any other state-changing operation the account intends to perform.
        // // Get the target address
        // address to = address(uint160(_transaction.to));
        // // Get the value, safely casting to uint128
        // uint128 value = Utils.safeCastToU128(_transaction.value);
        // // Get the transaction data
        // bytes memory data = _transaction.data;

        // if (to == address(DEPLOYER_SYSTEM_CONTRACT)) {
        //     // This is a deployment transaction.
        //     // We need to call the deployer system contract using SystemContractsCaller.
        //     uint32 gas = Utils.safeCastToU32(gasleft()); // Get remaining gas, safely cast to uint32
        //     SystemContractsCaller.systemCallWithPropagatedRevert(gas, to, value, data);
        // } else {
        //     // Handle normal external calls (to non-system contracts)
        //     bool success;
        //     assembly {
        //         // success := call(gas, to, value, in, insize, out, outsize)
        //         // gas(): current available gas for the call
        //         // to: the target address
        //         // value: the ETH value to send with the call
        //         // add(data, 0x20): pointer to the actual calldata (skipping the length prefix of bytes array)
        //         // mload(data): length of the calldata
        //         // 0, 0: pointer and length for return data (we are not capturing return data here)
        //         success := call(gas(), to, value, add(data, 0x20), mload(data), 0, 0)
        //     }
        //     if (!success) {
        //         revert ZkMinimalAccount__ExecutionFailed();
        //     }
        // }
        _executeTransaction(_transaction);
    }

    function executeTransactionFromOutside(Transaction memory _transaction) external payable override {
        // Actual execution logic for transactions initiated from outside
        // revert("Not implemented"); // Placeholder
        // Enables an external EOA or contract to submit a pre-signed transaction
        // for this account. The caller (msg.sender of this function) pays the gas.
        // Internal logic must rigorously verify the signature and nonce of the
        // wrapped '_transaction' against the account's rules.
        bytes4 magic = _validateTransaction(_transaction);
        // IMPORTANT: Always check the result of validation.
        // If the signature is not valid, or other validation checks fail,
        // _validateTransaction will return a magic value other than ACCOUNT_VALIDATION_SUCCESS_MAGIC.
        if (magic != ACCOUNT_VALIDATION_SUCCESS_MAGIC) {
            revert ZkMinimalAccount_InvalidSignature(); // Or a more generic validation failed error
        }
        _executeTransaction(_transaction);
    }

    function payForTransaction(
        bytes32 /*_txHash*/, // The hash of the transaction
        bytes32 /*_suggestedSignedHash*/, // The hash that was signed by the user
        Transaction memory _transaction // The transaction itself
    )
        external
        payable
    {
        // Logic for paying for the transaction, if not using a paymaster
        // revert("Not implemented"); // Placeholder
        // Implements the logic for the account to pay its own transaction fees.
        // This might involve checking balances and transferring the required
        // fee amount to the Bootloader.
        // In this minimal implementation, we can ignore _txHash and _suggestedSignedHash.
        // All necessary information for payment is contained within the _transaction struct.
        // The core logic relies on a helper function, payToTheBootloader,
        // which is part of the TransactionHelper library (via _transaction).
        bool success = _transaction.payToTheBootloader();

        // If the payment to the bootloader fails, revert the transaction.
        if (!success) {
            revert ZkMinimalAccount__FailedToPay();
        }
    }

    function prepareForPaymaster(
        bytes32 _txHash, // The hash of the transaction
        bytes32 _possibleSignedHash, // The hash that could be signed by the user
        Transaction memory _transaction // The transaction itself
    )
        external
        payable
    {
        // Logic for preparing the transaction for a paymaster
        // revert("Not implemented"); // Placeholder
        // Contains logic to prepare for a paymaster to sponsor the transaction.
        // This could involve approving the paymaster to spend tokens or
        // performing other checks required by the paymaster's policy.
        // This function is intentionally left empty.
        // In this example, we are not using a paymaster.
        // If a paymaster were to be used, this function would handle
        // the necessary preparations, such as approving token transfers
        // to the paymaster or other paymaster-specific logic.
    }

    ////////////////////////
    // INTERNAL FUNCTIONS //
    ////////////////////////
    /**
     * Interacting with the NONCE_HOLDER_SYSTEM_CONTRACT to increment the minimum nonce for the account, ensuring replay protection.

        Calculating the totalRequiredBalance for the transaction and checking if the account contract possesses sufficient funds.

        Encoding the transaction hash, converting it to an Ethereum signed message hash, and recovering the signer's address using ECDSA.recover.

        Comparing the recovered signer with the owner() of the account.

        Returning ACCOUNT_VALIDATION_SUCCESS_MAGIC (a specific bytes4 value) if the signature is valid, or bytes4(0) otherwise.
     */
    function _validateTransaction(Transaction memory _transaction) internal returns (bytes4 magic) {
        // Call nonceholder to increment nonce
        // This system call increments the nonce if the provided _transaction.nonce matches the current one.
        SystemContractsCaller.systemCallWithPropagatedRevert(
            uint32(gasleft()),
            address(NONCE_HOLDER_SYSTEM_CONTRACT),
            0,
            abi.encodeCall(INonceHolder.incrementMinNonceIfEquals, (_transaction.nonce))
        );
    
        // Check if the account has enough balance to cover the transaction's cost
        uint256 totalRequiredBalance = _transaction.totalRequiredBalance();
        if (totalRequiredBalance > address(this).balance) {
            revert ZkMinimalAccount__NotEnoughBalance();
        }
    
        // Verify the transaction signature
        bytes32 txHash = _transaction.encodeHash();
        bytes32 convertedHash = MessageHashUtils.toEthSignedMessageHash(txHash);
        address signer = ECDSA.recover(convertedHash, _transaction.signature);
        bool isValidSigner = signer == owner();
    
        if (isValidSigner) {
            magic = ACCOUNT_VALIDATION_SUCCESS_MAGIC;
        } else {
            magic = bytes4(0); // Indicates invalid signature
        }
        return magic;
    }

    /**
     * Extracting the target address (to), value, and data from the _transaction struct.

       Checking if the target address is the DEPLOYER_SYSTEM_CONTRACT. If so, it uses a system call for deployment.

       Otherwise, it performs a standard external call using assembly for efficiency and control.

       Reverting with ZkMinimalAccount_ExecutionFailed() if the external call is unsuccessful.
     */
    function _executeTransaction(Transaction memory _transaction) internal {
        address to = address(uint160(_transaction.to));
        uint128 value = Utils.safeCastToU128(_transaction.value);
        bytes memory data = _transaction.data;
    
        // Handle calls to the DEPLOYER_SYSTEM_CONTRACT for contract deployments
        if (to == address(DEPLOYER_SYSTEM_CONTRACT)) {
            uint32 gas = Utils.safeCastToU32(gasleft());
            SystemContractsCaller.systemCallWithPropagatedRevert(gas, to, value, data);
        } else {
            // Standard external call
            bool success;
            assembly {
                success := call(gas(), to, value, add(data, 0x20), mload(data), 0, 0)
            }
            if (!success) {
                revert ZkMinimalAccount_ExecutionFailed();
            }
        }
    }
}