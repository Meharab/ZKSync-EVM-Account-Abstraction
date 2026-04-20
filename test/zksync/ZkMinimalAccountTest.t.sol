// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {ZkMinimalAccount} from "src/zksync/ZkMinimalAccount.sol"; // Contract to be tested
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol"; // For test interactions
import {Transaction} from "lib/foundry-era-contracts/src/system-contracts/contracts/libraries/MemoryTransactionHelper.sol";

contract ZkMinimalAccountTest is Test {
    ZkMinimalAccount minimalAccount; // minimalAccount is an instance of the account abstraction contract
    ERC20Mock usdc; // usdc is an instance of ERC20Mock
    uint256 constant AMOUNT = 1e18; // A standard amount for minting/transfers & AMOUNT is a constant uint256
    bytes32 constant EMPTY_BYTES32 = bytes32(0);

    function setUp() public {
        minimalAccount = new ZkMinimalAccount(); // Directly instantiate for zkSync testing
        usdc = new ERC20Mock(); // Deploy a mock ERC20 token
    }

    function testZkOwnerCanExecuteCommands() public {
        // Arrange: Set up the preconditions for the test.
        address dest = address(usdc); // Target contract for the internal call (USDC token)
        uint256 value = 0;           // ETH value to send with the internal call (0 for token operations)

        // Calldata for usdc.mint(address(minimalAccount), AMOUNT)
        // the function call data to mint USDC to the minimalAccount.
        bytes memory functionData = abi.encodeWithSelector(
            ERC20Mock.mint.selector,
            address(minimalAccount), // Mint tokens to the minimalAccount
            AMOUNT                   // The amount defined as a constant
        );
        // bytes memory functionData = abi.encodeWithSignature("mint(address,uint256)", address(minimalAccount), AMOUNT);
        // the zkSync-specific transaction structure.
        // _createUnsignedTransaction is a helper function.
        // The `Transaction` struct can be large, contributing to "stack too deep" errors.
        Transaction memory transaction = _createUnsignedTransaction(
            minimalAccount.owner(), // 'from' is the owner of the smart account, is the AA contract itself, initiated by its owner
            113,                    // Transaction type for zkSync AA (0x71) (e.g., 0x71 or 113 for EIP712_TX_TYPE on zkSync)
            dest,                   // 'to' is the USDC contract address
            value,                  // 'value' is 0 for this mint call
            functionData            // 'data' is the encoded mint function call
        );

        // Act (This part will be different from Ethereum AA): Perform the action being tested.
        // Simulate the next transaction as being sent by the owner of the minimalAccount.
        // will involve constructing a Transaction struct and calling executeTransaction
        vm.prank(minimalAccount.owner());
        // The owner calls executeTransaction on their account abstraction contract.
        minimalAccount.executeTransaction(
            EMPTY_BYTES32, // _txHash (placeholder, may not be strictly validated in all AA implementations for owner calls)
            EMPTY_BYTES32, // _suggestedSignedHash (placeholder)
            transaction
        );

        // Assert: Verify the outcome of the action.
        // Check if the minimalAccount now has the minted USDC tokens.
        // will check if minimalAccount received the USDC tokens
        assertEq(usdc.balanceOf(address(minimalAccount)), AMOUNT, "USDC minting failed, balance should increase");
    }

    /*//////////// HELPERS ////////////*/
    // Simplified helper function structure
    function _createUnsignedTransaction(
        address from, // Should represent the account contract's address
        uint8 transactionType,
        address to,
        uint256 value,
        bytes memory data
    ) internal view returns (Transaction memory) {
        // Fetch the nonce for the 'minimalAccount' (our smart contract account)
        // Note: vm.getNonce is a Foundry cheatcode. In a real zkSync environment,
        // you'd query the NonceHolder system contract.
        uint256 nonce = vm.getNonce(address(minimalAccount)); // Nonce of the AA contract
        // ... other fields like gasLimit, gasPerPubdataByteLimit, maxFeePerGas, etc.
        // are populated according to zkSync specifications.
    
        // Initialize an empty array for factory dependencies
        bytes32[] memory factoryDeps = new bytes32[](0);
    
        return Transaction({
            txType: transactionType,         // e.g., 113 for zkSync AA
            from: uint256(uint160(from)),    // Cast 'from' address to uint256. For zkSync, 'from' in the Transaction struct is the AA itself
            to: uint256(uint160(to)),        // Cast 'to' address to uint256
            gasLimit: 16777216,              // Placeholder value (adjust as needed)
            gasPerPubdataByteLimit: 16777216, // Placeholder value
            maxFeePerGas: 16777216,           // Placeholder value
            maxPriorityFeePerGas: 16777216,   // Placeholder value
            paymaster: 0,                     // No paymaster for this example so Address of the paymaster (0 if none)
            nonce: nonce,                     // Use the fetched nonce
            value: value,                     // Value to be transferred
            reserved: [uint256(0), uint256(0), uint256(0), uint256(0)], // Default empty
            data: data,                       // Transaction calldata
            signature: hex"",                 // Empty signature for an unsigned transaction. Signature, empty for unsigned or to be signed later
            factoryDeps: factoryDeps,         // Empty factory dependencies. Dependencies for contract deployment
            paymasterInput: hex"",            // No paymaster input
            reservedDynamic: hex""            // Empty reserved dynamic sized reserved field
        });
    }
}