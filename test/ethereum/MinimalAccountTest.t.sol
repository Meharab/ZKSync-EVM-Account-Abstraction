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
            helperConfig.getConfig() // Contains EntryPoint address and EOA signer (owner) 
            // address(minimalAccount)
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
            sendPackedUserOpScript.generateSignedUserOperation(executeCallData, helperConfig.getConfig());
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
}