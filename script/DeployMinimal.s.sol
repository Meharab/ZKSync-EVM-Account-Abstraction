// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {MinimalAccount} from "src/ethereum/MinimalAccount.sol"; // Adjust path as needed
import {HelperConfig} from "./HelperConfig.s.sol"; // Relative path to HelperConfig

contract DeployMinimal is Script {

    function deployMinimalAccount() public returns (HelperConfig helperConfigInstance, MinimalAccount minimalAccountContract) {
        HelperConfig helperConfig = new HelperConfig();
        HelperConfig.NetworkConfig memory config = helperConfig.getConfig(); // Gets network-specific config

        // On local, config.account is now ANVIL_DEFAULT_ACCOUNT
        vm.startBroadcast(config.account); // Use the burner wallet from config for broadcasting

        MinimalAccount minimalAccount = new MinimalAccount(config.entryPoint);

        // The MinimalAccount constructor (if Ownable) might set config.account as owner if it's the broadcaster.
        // This explicit transfer ensures the script runner (msg.sender in script context) becomes the owner,
        // or reaffirms ownership if config.account == msg.sender.
        // It's often good practice for clarity and to ensure the intended final owner.
        if (minimalAccount.owner() != msg.sender) {
            // Set the owner of the smart contract account
            minimalAccount.transferOwnership(config.account); // Owner set to ANVIL_DEFAULT_ACCOUNT on local
        }
        
        vm.stopBroadcast();
        console2.log("DeployMinimal.s.sol:deployMinimalAccount - entryPoint: ", address(config.entryPoint));
        return (helperConfig, minimalAccount);
    }

    function run() public returns (HelperConfig, MinimalAccount) {
        return deployMinimalAccount();
    }
}