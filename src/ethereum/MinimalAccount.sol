// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IAccount} from "lib/account-abstraction/contracts/interfaces/IAccount.sol";
import {PackedUserOperation} from "lib/account-abstraction/contracts/interfaces/PackedUserOperation.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {SIG_VALIDATION_FAILED, SIG_VALIDATION_SUCCESS} from "lib/account-abstraction/contracts/core/Helpers.sol";
import {IEntryPoint} from "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";

// The flow for ERC-4337 typically involves an EntryPoint contract
// calling into this account contract.
contract MinimalAccount is IAccount, Ownable {
    ////////////////////////////////////////////////////////////////
    //                         ERRORS                             //
    ////////////////////////////////////////////////////////////////
    error MinimalAccount__NotFromEntryPoint();
    error MinimalAccount__NotFromEntryPointOrOwner(); 
    error MinimalAccount__CallFailed(bytes result);   

    ////////////////////////////////////////////////////////////////
    //                    STATE VARIABLES                         //
    ////////////////////////////////////////////////////////////////
    IEntryPoint private immutable i_entryPoint;

    ////////////////////////////////////////////////////////////////
    //                        MODIFIERS                           //
    ////////////////////////////////////////////////////////////////
    modifier requireFromEntryPoint() {
        if (msg.sender != address(i_entryPoint)) {
            revert MinimalAccount__NotFromEntryPoint();
        }
        _; // This placeholder executes the body of the function the modifier is applied to.
    }

    modifier requireFromEntryPointOrOwner() { 
        if (msg.sender != address(i_entryPoint) && msg.sender != owner()) {
            revert MinimalAccount__NotFromEntryPointOrOwner();
        }
        _;
    }

    ////////////////////////////////////////////////////////////////
    //                        FUNCTIONS                           //
    ////////////////////////////////////////////////////////////////
    constructor(address entryPoint) Ownable(msg.sender) {
        i_entryPoint = IEntryPoint(entryPoint);
    }

    receive() external payable {}

    ////////////////////////////////////////////////////////////////
    //                   EXTERNAL FUNCTIONS                       //
    ////////////////////////////////////////////////////////////////
    function execute(address dest, uint256 value, bytes calldata functionData)
        external
        payable // Make it payable if it can forward ETH
        requireFromEntryPointOrOwner 
    {
        (bool success, bytes memory result) = dest.call{value: value}(functionData);
        // if (!success) {
        //     revert MinimalAccount__CallFailed(result);
        // }
        if (!success) {
            assembly {
                revert(add(result, 0x20), mload(result))
            }
        }
    }

    /**
     * Below is a detailed explanation of each field:

        address sender

        Purpose: This field specifies the address of the smart contract account that intends to execute the operation. It is the account being controlled by this UserOperation.

        Significance: In the context of account abstraction, this sender is not an Externally Owned Account (EOA) but rather a smart contract wallet, such as our MinimalAccount example. This is the account that will ultimately perform the desired action.

        uint256 nonce

        Purpose: The nonce is a unique, sequential number used by the sender account to prevent replay attacks. Each UserOperation must have a unique nonce to ensure it's processed only once.

        Significance: Similar to the nonce used by EOAs to order transactions, this field ensures that malicious actors cannot resubmit a previously executed UserOperation. It acts as a sequence number for operations originating from the smart contract account, ensuring ordered and unique execution.

        bytes initCode

        Purpose: This field contains the bytecode necessary to deploy the sender smart contract account if it does not already exist. It typically includes the factory contract address and the constructor arguments for the new account.

        Significance: If the sender account already exists on the blockchain, initCode will be empty. This mechanism allows for counterfactual account deployment, where an account address can be determined and funded before its actual deployment. For scenarios dealing with already deployed accounts, this field can often be set to empty bytes.

        bytes callData

        Purpose: This is the core of the UserOperation, containing the actual instruction set for the sender account to execute. It usually consists of a function selector and ABI-encoded arguments for a function call.

        Significance: This field dictates what action the smart contract account will perform. For example, it could specify a call to the approve function on a token contract for a certain number of tokens, a transfer of assets, or any other interaction with the blockchain. This is effectively the "payload" or "intent" of the transaction.

        bytes32 accountGasLimits

        Purpose: This field contains packed gas limits relevant to the execution of the UserOperation by the account. It typically bundles verificationGasLimit (gas allocated for the validateUserOp function) and callGasLimit (gas allocated for executing the callData).

        Significance: Proper gas limit specification is crucial for ensuring the UserOperation can be processed without running out of gas during its validation or execution phases. These are the gas limits directly associated with the smart contract account's operations.

        uint256 preVerificationGas

        Purpose: This value represents the gas cost incurred before the validateUserOp function is called by the EntryPoint contract. It covers overheads like hashing the UserOperation, SLOADs from storage to fetch account nonces or check for existing deployments, and other preparatory steps performed by the bundler or EntryPoint.

        Significance: It ensures that the bundler (the entity submitting the UserOperation to the EntryPoint) is compensated for these preliminary gas expenses, which are not part of the validateUserOp or the main execution call.

        bytes32 gasFees

        Purpose: This field holds packed gas fee parameters, specifically maxFeePerGas and maxPriorityFeePerGas. These are analogous to the EIP-1559 gas parameters for standard Ethereum transactions.

        Significance: It allows the user to specify their willingness to pay for gas, influencing how quickly their UserOperation is picked up by bundlers and included in a block. These parameters manage the different gas fees associated with the transaction.

        bytes paymasterAndData

        Purpose: If a Paymaster is sponsoring the transaction (i.e., paying the gas fees on behalf of the user), this field contains the Paymaster's contract address and any additional data the Paymaster requires for its own validation logic (e.g., a signature from the user authorizing the Paymaster).

        Significance: This field is key to enabling gas abstraction. By default, the sender account must have sufficient funds to cover gas costs. However, with a Paymaster, a third party can cover these fees, meaning the user's smart contract account might not need to hold native currency. If no Paymaster is used, this field remains empty.

        bytes signature

        Purpose: This field contains the cryptographic signature that authenticates the UserOperation. The sender account's validateUserOp function is responsible for verifying this signature against a userOpHash. The userOpHash is a hash of the PackedUserOperation's fields, the EntryPoint contract's address, and the current chain ID.

        Significance: This is a critical security component. It proves that the owner of the sender account has authorized this specific operation. Account abstraction allows for flexible signature schemes beyond the standard ECDSA used by EOAs. The validateUserOp function in the smart contract account will implement custom logic to determine what constitutes a valid signature (e.g., multi-sig, social recovery mechanisms, passkeys, etc.). The inclusion of the EntryPoint address and chain ID in the signed data is crucial for preventing replay attacks across different chains or different EntryPoint contract implementations 
     */
    function validateUserOp(
        PackedUserOperation calldata userOp, // The packed UserOperation data
        bytes32 userOpHash,                 // A hash of the userOp, used as the basis for the signature
        uint256 missingAccountFunds         // Funds needed for the operation if the account hasn't pre-deposited enough into the EntryPoint
    ) external override requireFromEntryPoint returns (uint256 validationData) { // Returns data indicating validity and optional time constraints
        // TODO: Implement actual validation logic (signature, nonce)
        // This function will be implemented to validate the user operation.
        validationData = _validateSignature(userOp, userOpHash);
        if (validationData != SIG_VALIDATION_SUCCESS) {
            return validationData;
        }
    
        // Placeholder for other validation steps:
        // _validateNonce(userOp.nonce); // Important for replay protection
        // _payPrefund(missingAccountFunds); // Logic to pay the EntryPoint if needed

        _payPrefund(missingAccountFunds);
    
        // If all checks pass up to this point, including signature.
        // For this lesson, we are only focusing on signature validation for the return.
        // In a complete implementation, if nonce and prefund also passed,
        // we'd still return the validationData which might be SIG_VALIDATION_SUCCESS
        // or a packed value if using timestamps.
    
        return validationData; // This will be SIG_VALIDATION_SUCCESS or SIG_VALIDATION_FAILED from _validateSignature
    }

    // Helper function definition
    function _validateSignature(PackedUserOperation calldata userOp, bytes32 userOpHash) internal view returns (uint256 validationData) {
        // A signature is valid if it's from the MinimalAccount owner
        bytes32 ethSignedMessageHash = MessageHashUtils.toEthSignedMessageHash(userOpHash);
        address signer = ECDSA.recover(ethSignedMessageHash, userOp.signature);
    
        if (signer == address(0) || signer != owner()) { // Also check for invalid signature recovery
            return SIG_VALIDATION_FAILED; // Returns 1
        }
    
        return SIG_VALIDATION_SUCCESS; // Returns 0
    }

    function _payPrefund(uint256 missingAccountFunds) internal {
        if (missingAccountFunds != 0) {
            (bool success, ) = address(msg.sender).call{value: missingAccountFunds, gas: type(uint256).max}("");
            if (!success) {
                revert("Failed to pay prefund");
            }
        }
    }

    //////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////// GETTERS ////////////////////////////////////
    //////////////////////////////////////////////////////////////////////////////
    
    function getEntryPoint() external view returns (address) {
        return address(i_entryPoint);
    }
}