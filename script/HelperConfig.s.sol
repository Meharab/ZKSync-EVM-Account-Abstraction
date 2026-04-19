// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {EntryPoint} from "lib/account-abstraction/contracts/core/EntryPoint.sol";

contract HelperConfig is Script {
    // Configuration struct
    struct NetworkConfig {
        address entryPoint;
        address account; // Deployer/burner wallet address
    }

    // Chain ID Constants
    uint256 constant ETH_SEPOLIA_CHAIN_ID = 11155111;
    uint256 constant ZKSYNC_SEPOLIA_CHAIN_ID = 300;
    uint256 constant LOCAL_CHAIN_ID = 31337; // Anvil default

    // Official Sepolia EntryPoint address: 0x5FF137D4b0FDCD49DcA30c7CF57E578a026d2789
    address constant BURNER_WALLET = 0x55F710a5509f4a8a8fE8a41dF476e51daD401454; 
    // address constant FOUNDRY_DEFAULT_WALLET = 0x1804c8AB1F12E6bbf3894d4083f33e07309d1f38; // Example default
    // Anvil's first default account address (corresponds to ANVIL_DEFAULT_KEY)
    address constant ANVIL_DEFAULT_ACCOUNT = 0x70997970C51812dc3A010C7d01b50e0d17dc79C8; // 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266; 

    // State Variables
    NetworkConfig public localNetworkConfig;
    mapping(uint256 chainId => NetworkConfig) public networkConfigs;

    constructor() {
        networkConfigs[ETH_SEPOLIA_CHAIN_ID] = getEthSepoliaConfig();
        networkConfigs[ZKSYNC_SEPOLIA_CHAIN_ID] = getZkSyncSepoliaConfig();
    }

    function getEthSepoliaConfig() public pure returns (NetworkConfig memory) {
        return NetworkConfig({
            entryPoint: 0x5FF137D4b0FDCD49DcA30c7CF57E578a026d2789,
            account: BURNER_WALLET
        });
    }

    function getZkSyncSepoliaConfig() public pure returns (NetworkConfig memory) {
        // ZKSync Era has native account abstraction; an external EntryPoint might not be used in the same way.
        // address(0) is used as a placeholder or to indicate reliance on native mechanisms.
        return NetworkConfig({
            entryPoint: address(0),
            account: BURNER_WALLET
        });
    }

    // function getOrCreateAnvilEthConfig() public returns (NetworkConfig memory) {
    //     if (localNetworkConfig.account != address(0)) {
    //         return localNetworkConfig;
    //     }
    //     // For local Anvil network, we might need to deploy a mock EntryPoint
    //     // address mockEntryPointAddress = deployMockEntryPoint(); // Placeholder
    //     // For now, let's use Sepolia's EntryPoint or a defined mock if available
    //     // This part would involve deploying a mock EntryPoint if one doesn't exist.
    //     // For simplicity in this example, we'll assume a mock or reuse Sepolia's for structure.
    //     // In a real scenario, you'd deploy a MockEntryPoint.sol here.
    //     // Example: localNetworkConfig = NetworkConfig({ entryPoint: mockEntryPointAddress, account: BURNER_WALLET });
    //     // Fallback for this lesson (actual mock deployment not shown):
    //     NetworkConfig memory sepoliaConfig = getEthSepoliaConfig(); // Or a specific local mock entry point
    //     localNetworkConfig = NetworkConfig({
    //         entryPoint: sepoliaConfig.entryPoint, // Replace with actual mock entry point if deployed
    //         account: BURNER_WALLET
    //     });
    //     return localNetworkConfig;
    // }

    function getOrCreateAnvilEthConfig(address deployerKey) public returns (NetworkConfig memory) {
        if (localNetworkConfig.entryPoint != address(0)) {
            return localNetworkConfig;
        }
        // If account not set or deployerKey not provided effectively, return config with the default foundry wallet
        // Or use deployerKey if it's valid.
        address accountToUse = deployerKey == address(0) ? ANVIL_DEFAULT_ACCOUNT : deployerKey;
        // localNetworkConfig = NetworkConfig({
        //     entryPoint: address(0), 
        //     account: accountToUse
        // });

        console2.log("Deploying mocks for local Anvil network...");
        vm.startBroadcast(accountToUse);
        // Use Anvil's default account for broadcasting deployments on the local chain
        EntryPoint entryPoint = new EntryPoint(); // Deploying the EntryPoint contract
        console2.log("Deployed EntryPoint at: ", address(entryPoint));
        vm.stopBroadcast();

        // Store the deployed EntryPoint address in our configuration
        // Create and cache the local network config using Anvil's default account
        localNetworkConfig = NetworkConfig({
            entryPoint: address(entryPoint),
            account: accountToUse //FOUNDRY_DEFAULT_WALLET // Example EOA/signer
        });
        networkConfigs[LOCAL_CHAIN_ID] = localNetworkConfig;

        return localNetworkConfig;
    }

    function getConfigByChainId(uint256 chainId) public returns (NetworkConfig memory) {
        if (chainId == LOCAL_CHAIN_ID) {
            return getOrCreateAnvilEthConfig(localNetworkConfig.entryPoint);
        }
        if (networkConfigs[chainId].account != address(0)) { // Check if config exists
            return networkConfigs[chainId];
        }
        revert("HelperConfig__InvalidChainId()");
    }

    function getConfig() public returns (NetworkConfig memory) {
        console2.log("HelperConfig.s.sol:getConfig - entryPoint: ", getConfigByChainId(block.chainid).entryPoint);
        return getConfigByChainId(block.chainid);
    }
}