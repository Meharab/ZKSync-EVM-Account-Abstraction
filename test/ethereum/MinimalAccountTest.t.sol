// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test, console2} from "forge-std/Test.sol";
import {MinimalAccount} from "src/ethereum/MinimalAccount.sol";
import {DeployMinimal} from "script/DeployMinimal.s.sol";
import {HelperConfig} from "script/HelperConfig.s.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {SendPackedUserOp, PackedUserOperation} from "script/SendPackedUserOp.s.sol"; // Assuming PackedUserOperation is exported or accessible
import {IEntryPoint} from "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

contract MinimalAccountTest is Test {
    using MessageHashUtils for bytes32;

    HelperConfig helperConfig;
    MinimalAccount minimalAccount;
    ERC20Mock usdc;
    uint256 constant AMOUNT = 10e18; // Standard amount for minting (1 token with 18 decimals)
    address randomUser = makeAddr("randomUser"); // A deterministic address for non-owner tests

    SendPackedUserOp sendPackedUserOpScript;
    HelperConfig.NetworkConfig activeNetworkConfig;
    address owner; // EOA owner of minimalAccount
    // EntryPoint mockEntryPoint; // Deployed mock EntryPoint instance

    function setUp() public {
        DeployMinimal deployMinimal = new DeployMinimal();
        // Deploy MinimalAccount using our deployment script
        (helperConfig, minimalAccount) = deployMinimal.deployMinimalAccount();
        // Deploy a mock USDC token for interaction
        usdc = new ERC20Mock();
        
        // ... (deploy MinimalAccount, get owner, deploy mock EntryPoint)
        // owner = address(0x...); // Your EOA
        // minimalAccount = new MinimalAccount(owner);
        // mockEntryPoint = new EntryPoint();

        sendPackedUserOpScript = new SendPackedUserOp();
        // Configure activeNetworkConfig for local testing
        // This typically comes from a HelperConfig instance
        // For this example, we'll manually set it up assuming Anvil.
        // In a real HelperConfig, this would be fetched.
        // helperConfig = new HelperConfig();
        // activeNetworkConfig = helperConfig.getOrCreateAnvilEthConfig(helperConfig.getConfig().entryPoint); // Or however you get your local config
        // If EntryPoint wasn't deployed via HelperConfig for the test, assign it:
        // activeNetworkConfig.entryPoint = address(mockEntryPoint);
        // activeNetworkConfig.account = owner; // The EOA signing for the smart account

        // Initialize the SendPackedUserOp script's helperConfig if it relies on it internally
        // sendPackedUserOpScript.helperConfig = helperConfig;
        // vm.deal(address(helperConfig.getConfig().entryPoint), 100 ether);
    }

    // USDC Mint
    // msg.sender -> MinimalAccount
    // approve some amount
    // USDC contract
    // come from the entrypoint
    function testOwnerCanExecuteCommands() public {
        // Arrange
        assertEq(usdc.balanceOf(address(minimalAccount)), 0, "Initial USDC balance should be 0");
        address dest = address(usdc); // Target contract is the mock USDC
        uint256 value = 0;           // No ETH value sent in the internal call from account to USDC
        
        // Prepare calldata for: usdc.mint(address(minimalAccount), AMOUNT)
        bytes memory functionData = abi.encodeWithSelector(
            ERC20Mock.mint.selector,      // Function selector for mint(address,uint256)
            address(minimalAccount),      // Argument 1: recipient of minted tokens
            AMOUNT                        // Argument 2: amount to mint
        );
    
        // Act
        // Impersonate the owner of the MinimalAccount for the next call
        vm.prank(minimalAccount.owner()); 
        minimalAccount.execute(dest, value, functionData); // Owner calls execute
    
        // Assert
        // Check if MinimalAccount now has the minted USDC
        assertEq(usdc.balanceOf(address(minimalAccount)), AMOUNT, "MinimalAccount should have minted USDC");
    }

    function testNonOwnerCannotExecuteCommands() public {
        // Arrange
        address dest = address(usdc);
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(
            ERC20Mock.mint.selector,
            address(minimalAccount),
            AMOUNT
        );
    
        // Act & Assert (Combined using expectRevert)
        vm.prank(randomUser); // Impersonate a random, non-owner address
    
        // Expect the call to revert with the specific error from the modifier
        // MinimalAccount__NotFromEntryPointOrOwner is the custom error
        vm.expectRevert(MinimalAccount.MinimalAccount__NotFromEntryPointOrOwner.selector);
        minimalAccount.execute(dest, value, functionData); // Attempt to call execute
    }

    function testRecoverSignedOp() public {
        // Arrange:
        assertEq(usdc.balanceOf(address(minimalAccount)), 0);
        // Note: MinimalAccount's owner is set during its deployment via DeployMinimal.s.sol.
        // On the local chain, helperConfig.getConfig().account (used for ownership) will be ANVIL_DEFAULT_ACCOUNT.

        // 1. Define the target call data (e.g., minting USDC through the MinimalAccount)
        // uint256 AMOUNT = 100e6; // Example amount
        address dest = address(usdc);
        uint256 value = 0;
        // Assume 'usdc' is an ERC20Mock instance deployed in setUp
        bytes memory functionDataForUSDCMint = abi.encodeWithSelector(
            usdc.mint.selector,
            address(minimalAccount), // Mint to the smart account itself
            AMOUNT
        );

        // 2. Define the callData for MinimalAccount.execute
        // This is what the EntryPoint will use to call our smart account.
        bytes memory executeCallData = abi.encodeWithSelector(
            minimalAccount.execute.selector,
            dest,                      // dest: the USDC contract
            value,                     // value: no ETH sent with this call
            functionDataForUSDCMint    // data: the encoded call to usdc.mint
        );

        // 3. Generate the signed PackedUserOperation
        // Note: If generateSignedUserOperation needs the private key for testing as discussed,
        // that logic would be inside it or passed appropriately.
        // Here, we assume config.account (owner) is usable by vm.sign IF workaround is applied
        // or if this test itself is run as a script with --account.
        // For pure 'forge test', the private key workaround inside generateSignedUserOperation is needed.
        // Generate the signed UserOperation using the refactored script
        PackedUserOperation memory packedUserOp = sendPackedUserOpScript.generateSignedUserOperation(
            executeCallData,
            // activeNetworkConfig 
            helperConfig.getConfig(), // Contains EntryPoint address and EOA signer (owner) 
            // address(minimalAccount)
            address(minimalAccount) // Pass the correct smart contract account address
        );

        // 4. Get the userOpHash again (as the EntryPoint would calculate it)
        // Ensure we use the same EntryPoint address as used during signing.
        // Get the UserOperation hash (as the EntryPoint would compute it)
        bytes32 userOperationHash = IEntryPoint(helperConfig.getConfig().entryPoint).getUserOpHash(packedUserOp);
        bytes32 digestToRecover = userOperationHash.toEthSignedMessageHash(); // Ensure same hashing convention
        // bytes32 userOperationHash = IEntryPoint(activeNetworkConfig.entryPoint)
        //     .getUserOpHash(packedUserOp);

        // Act:
        // Recover the signer's address from the EIP-191 compliant digest and the signature.
        // The digest MUST match what was signed.
        address actualSigner = ECDSA.recover(
            digestToRecover, // Re-apply EIP-191 for recovery
            packedUserOp.signature
        );

        // Assert:
        // Check if the recovered signer matches the owner of the MinimalAccount
        // On local chain, minimalAccount.owner() should be ANVIL_DEFAULT_ACCOUNT
        // and actualSigner should also be ANVIL_DEFAULT_ACCOUNT because ANVIL_DEFAULT_KEY was used for signing.
        assertEq(actualSigner, minimalAccount.owner(), "Recovered signer does not match account owner"); 
    }

    // 1. Sign user ops
    // 2. Call validate userops
    // 3. Assert the return is correct
    function testValidationOfUserOps() public {
        // Arrange
        // 1. Initial State Check: We begin by asserting that the minimalAccount initially holds zero USDC, ensuring a clean state for our test.
        assertEq(usdc.balanceOf(address(minimalAccount)), 0);
        /**
         * 2. Operation Parameters: We define the parameters for the user operation. In this example, the operation intends to mint USDC to the minimalAccount.

            i. dest: The target address for the operation (the USDC contract).

            ii. value: The amount of Ether to send with the call (0 in this case).

            iii. functionData: The encoded call data for the mint function on the IERC20Mock (USDC) contract.
         */
        address dest = address(usdc);
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(usdc.mint.selector, address(minimalAccount), AMOUNT);
        // 3. Encoding executeCallData: This is the payload that the MinimalAccount.execute function will eventually process. It bundles the dest, value, and functionData.
        bytes memory executeCallData =
            abi.encodeWithSelector(MinimalAccount.execute.selector, dest, value, functionData);
        // 4. Generating a Signed PackedUserOperation: Using a helper function (sendPackedUserOp.generateSignedUserOperation), we create a PackedUserOperation (named packedUserOp). This structure contains the executeCallData and, crucially, is signed by the designated owner of the minimalAccount.
        PackedUserOperation memory packedUserOp =
            sendPackedUserOpScript.generateSignedUserOperation(executeCallData, helperConfig.getConfig(), address(minimalAccount));
        // 5. Calculating userOperationHash: The EntryPoint contract calculates a unique hash for each user operation. We replicate this by calling getUserOpHash on an IEntryPoint interface, passing our packedUserOp.
        bytes32 userOperationHash = IEntryPoint(helperConfig.getConfig().entryPoint).getUserOpHash(packedUserOp);
        // 6. Defining missingAccountFunds: This parameter is part of the validateUserOp signature and relates to the pre-funding mechanism where the account might need to compensate the EntryPoint for gas. For this specific test, its precise value isn't critical to the validation logic itself, so an arbitrary value like 1e18 is used. The focus here is on the account's ability to correctly process the validation request, not the gas payment details.
        uint256 missingAccountFunds = 1e18;

        // Act
        console2.log("MinimalAccountTest.t.sol:MinimalAccountTest - entryPoint): ", address(helperConfig.getConfig().entryPoint));
        vm.deal(address(minimalAccount), 1e18);
        vm.prank(address(helperConfig.getConfig().entryPoint));
        uint256 validationData = minimalAccount.validateUserOp(
            packedUserOp,
            userOperationHash,
            missingAccountFunds
        );
        console2.log("MinimalAccountTest.t.sol:MinimalAccountTest - entryPoint): ", address(helperConfig.getConfig().entryPoint));
        // Assert
        assertEq(validationData, 0);
    }

    function testEntryPointCanExecuteCommands() public {
        // Arrange
        // 1. Initial Balance Assertion: We first assert that our minimalAccount (the smart contract account) starts with a USDC balance of 0. This ensures we're starting from a known state.
        // Assert initial state
        assertEq(usdc.balanceOf(address(minimalAccount)), 0);
        /**
         * 2. Defining Call Parameters:
            dest: This is set to the address of our mock USDC contract. It's the target contract for the internal call our smart account will make.
            value: This is set to 0, as the mint function we intend to call doesn't require any Ether to be sent with it.
         */
        address dest = address(usdc);
        uint256 value = 0;
        // 3. Crafting functionData: This byte string represents the encoded call to the ERC20Mock.mint function. Our goal is for the minimalAccount to mint AMOUNT (a predefined constant) of USDC tokens to itself.
        bytes memory functionData = abi.encodeWithSelector(ERC20Mock.mint.selector, address(minimalAccount), AMOUNT);
        // 4. Creating executeCallData: This is the data for the call that the EntryPoint will make to our minimalAccount. It's an encoded call to the MinimalAccount.execute function. The execute function, in turn, will use the dest, value, and functionData prepared above to make the actual call to the USDC contract's mint function.
        bytes memory executeCallData = abi.encodeWithSelector(MinimalAccount.execute.selector, dest, value, functionData);
        // 5. Generating a packedUserOp: We use our sendPackedUserOp.generateSignedUserOperation helper function. This utility takes the executeCallData and other necessary parameters (like nonce, gas limits, etc., handled by helperConfig.getConfig()) to construct and sign a PackedUserOperation. This packedUserOp is what a bundler would typically receive and submit.
        PackedUserOperation memory packedUserOp;
        packedUserOp = sendPackedUserOpScript.generateSignedUserOperation(executeCallData, helperConfig.getConfig(), address(minimalAccount));
        // 6. Funding the Smart Contract Account: This is a new and crucial step for this test. We must fund the minimalAccount with Ether. Why? Because in this basic ERC-4337 flow without a Paymaster, the EntryPoint contract needs to withdraw funds from the minimalAccount to compensate the bundler (represented by randomUser in our test) for the gas costs incurred in processing the UserOperation.We'll use Foundry's vm.deal cheatcode to send 1 ETH to the minimalAccount.
        // In the Arrange section of testEntryPointCanExecuteCommands
        vm.deal(address(minimalAccount), 1e18); // Deals 1 ETH to minimalAccount
        // 7. For our test, we'll create a single-element array containing the packedUserOp we generated in the "Arrange" phase. beneficiary: This is the address that will receive the gas fee compensation for successfully processing the UserOperation(s). In our test, this is the randomUser (our simulated bundler).
        // Before the handleOps call
        PackedUserOperation[] memory ops = new PackedUserOperation[](1);
        ops[0] = packedUserOp;
    
        // Act 
        // The "Act" phase of our test simulates the core interaction where a bundler submits the UserOperation to the EntryPoint.
        // 1. Simulating the Bundler: We use Foundry's vm.prank(randomUser) cheatcode. This makes the subsequent contract call appear as if it's originating from randomUser. In the ERC-4337 ecosystem, randomUser represents any bundler or "Alt Mempool Node" that has picked up the UserOperation.
        vm.prank(randomUser);
        // 2. Calling handleOps on the EntryPoint: The bundler (randomUser) now calls the handleOps function on the deployed EntryPoint contract. ops: This parameter is an array of PackedUserOperation structs. Bundlers can submit multiple UserOperations in a single batch. Here, helperConfig.getConfig().entryPoint provides the address of our deployed EntryPoint contract. We cast randomUser to payable because the beneficiary parameter expects a payable address to receive Ether. This handleOps call is the trigger for the EntryPoint to validate our UserOperation and, if valid, execute its callData on the minimalAccount.
        IEntryPoint(helperConfig.getConfig().entryPoint).handleOps(ops, payable(randomUser));
        // Assert
        // This line checks if the minimalAccount's balance of USDC tokens is now equal to AMOUNT. If the EntryPoint successfully instructed the minimalAccount to execute the mint function, this assertion will pass.
        assertEq(usdc.balanceOf(address(minimalAccount)), AMOUNT);
    }
}