// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {PackedUserOperation} from "lib/account-abstraction/contracts/interfaces/PackedUserOperation.sol";
import {HelperConfig} from "script/HelperConfig.s.sol"; 
import {IEntryPoint} from "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {MinimalAccount} from "src/ethereum/MinimalAccount.sol";

contract SendPackedUserOp is Script {
    // Make sure MessageHashUtils is available for bytes32
    using MessageHashUtils for bytes32;

    // HelperConfig public helperConfig;

    function run() public {
        //mainnet setup
        HelperConfig helperConfig = new HelperConfig();
        address dest = 0xaf88d065e77c8cC2239327C5EDb3A432268e5831; // Arbitrum Mainnet USDC
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(
            IERC20.approve.selector,
            0x9EA9b0cc1919def1A3CfAEF4F7A66eE3c36F86fC, // Spender address (another EOA)
            1e18 // Amount to approve (Note: USDC has 6 decimals, so 1e18 is a very large USDC amount)
        );
        bytes memory executeCallData = abi.encodeWithSelector(
            MinimalAccount.execute.selector,
            dest,
            value,
            functionData
        );
        // The MinimalAccount address deployed earlier
        address minimalAccountAddress = address(0x03Ad95a54f02A40180D45D76789C448024145aaF);
        PackedUserOperation memory userOp = generateSignedUserOperation(
            executeCallData,
            helperConfig.getConfig(), // Contains network config like EntryPoint address
            minimalAccountAddress
        );
        PackedUserOperation[] memory ops = new PackedUserOperation[](1);
        ops[0] = userOp;
        vm.startBroadcast();
        // The beneficiary address receives gas refunds
        address payable beneficiary = payable(helperConfig.getConfig().account); // Typically the burner account
        IEntryPoint(helperConfig.getConfig().entryPoint).handleOps(ops, beneficiary);
        vm.stopBroadcast();
    } 

    function generateSignedUserOperation(
        bytes memory callData,        // The target call data for the smart account's execution
        HelperConfig.NetworkConfig memory config, // Network config containing EntryPoint address and signer
        address minimalAccount // New parameter for the smart contract account
    ) public
        view // Function doesn't modify state, safe to be view
        returns (PackedUserOperation memory)
    {
        // Step 1: Generate the Unsigned UserOperation
        // Fetch the nonce for the sender (smart account address) from the EntryPoint
        // For simplicity, we'll assume the 'config.account' is the smart account for now,
        // though in reality, this would be the smart account address, and config.account the EOA owner.
        // Nonce would be: IEntryPoint(config.entryPoint).getNonce(config.account, nonceKey);
        // For this example, let's use a placeholder nonce or assume it's passed in.
        // uint256 nonce = IEntryPoint(config.entryPoint).getNonce(config.account, 0); // Simplified nonce retrieval
        // In this setup, config.account (EOA) is used as the UserOp sender.
        // Use minimalAccount for nonce and for the UserOperation's sender
        uint256 nonce = vm.getNonce(minimalAccount) - 1; // Corrected nonce for the first UserOp 
        console2.log("SendPackedUserOp.s.sol:generateSignedUserOperation - entryPoint: ", config.entryPoint);

        PackedUserOperation memory userOp = _generateUnsignedUserOperation(
            callData,
            minimalAccount, // This should be the smart account address
            nonce
        );

        // Step 2: Get the userOpHash from the EntryPoint
        // We need to cast the config.entryPoint address to the IEntryPoint interface
        bytes32 userOpHash = IEntryPoint(config.entryPoint).getUserOpHash(userOp);

        // Prepare the hash for EIP-191 signing (standard Ethereum signed message)
        // This prepends "\x19Ethereum Signed Message:\n32" and re-hashes.
        // the hash for eth_sign convention (includes prefixing)
        bytes32 digest = userOpHash.toEthSignedMessageHash();

        // Step 3: Sign the digest conditionally
        // 'config.account' here is the EOA that owns/controls the smart account.
        // This EOA must be unlocked for vm.sign to work without a private key.
        uint8 v;
        bytes32 r;
        bytes32 s;
    
        // Anvil's first default private key (0xac0974bec39a17e36ba46cd5f4d73f4a94f82f9492b3e9ec6b2a0c50be290690)
        // This can be found by running `anvil` in your terminal.
        uint256 ANVIL_DEFAULT_KEY = 0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d; 
        // 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80; 
    
        if (block.chainid == 31337) { // Local Anvil chain ID
            // Use the known Anvil private key for signing on the local chain
            (v, r, s) = vm.sign(ANVIL_DEFAULT_KEY, digest);
        } else { 
            // For testnets (e.g., Sepolia), use the account from config (e.g., BURNER_WALLET).
            // Foundry will use the private key associated with this address (e.g., from .env via vm.startBroadcast).
            (v, r, s) = vm.sign(config.account, digest);
        }

        // Construct the final signature.
        // IMPORTANT: The order is R, S, V (abi.encodePacked(r, s, v)).
        // This differs from vm.sign's return order (v, r, s).
        userOp.signature = abi.encodePacked(r, s, v);

        return userOp;
    }

    // Helper function to populate the UserOperation fields (excluding signature)
    function _generateUnsignedUserOperation(
        bytes memory callData,
        address sender, // Smart account address
        uint256 nonce
    ) internal pure returns (PackedUserOperation memory) {
        // Example gas parameters (these may need tuning)
        uint128 verificationGasLimit = 16777216; 
        uint128 callGasLimit = verificationGasLimit; // Often different in practice
        uint128 maxPriorityFeePerGas = 256; 
        uint128 maxFeePerGas = maxPriorityFeePerGas; // Simplification for example
    
        // Pack accountGasLimits: (verificationGasLimit << 128) | callGasLimit
        bytes32 accountGasLimits = bytes32(
            (uint256(verificationGasLimit) << 128) | uint256(callGasLimit)
        );
    
        // Pack gasFees: (maxFeePerGas << 128) | maxPriorityFeePerGas
        bytes32 gasFees = bytes32(
            (uint256(maxFeePerGas) << 128) | uint256(maxPriorityFeePerGas)
        );
    
        return PackedUserOperation({
            sender: sender,
            nonce: nonce,
            initCode: hex"", // Empty for existing accounts or Assuming account is already deployed. Provide if deploying.
            callData: callData,
            accountGasLimits: accountGasLimits,
            preVerificationGas: verificationGasLimit, // Often related to verificationGasLimit and Needs proper estimation
            gasFees: gasFees,
            paymasterAndData: hex"", // Empty if not using a paymaster (No paymaster for this example)
            signature: hex"" // Crucially, the signature is blank for an unsigned operation
        });
    }
}