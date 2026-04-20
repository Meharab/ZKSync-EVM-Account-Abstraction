# Ethereum Account Abstraction: EIP-4337
The Ethereum Improvement Proposal EIP-4337 introduces a novel way to achieve Account Abstraction on Ethereum without requiring consensus-layer changes. Let's break down its core components and flow.

# Core Concept: Programmable Transaction Validity

The fundamental shift with EIP-4337 is the decoupling of transaction validation from the traditional reliance on an Externally Owned Account's (EOA) private key signature. Instead, Account Abstraction empowers a smart contract, known as an "Account Contract" or "Smart Account," to define its own arbitrary validation logic. This means virtually any programmed condition can be used to authorize a transaction for that account.

Examples of custom validation logic include:

- Multi-signature approvals by a group of trusted friends.

- Validation using a Google session key for enhanced usability.

- Pre-defined spending limits for transactions.

- Parental controls on a child's digital wallet.

- Any other custom rule expressible in smart contract code.

# The EIP-4337 Transaction Flow

Interacting with a Smart Account under EIP-4337 involves a multi-step process, orchestrated off-chain and on-chain:

- **Step 1 (Off-Chain):** *User Creates a "UserOperation" (UserOp) - *
Instead of a standard Ethereum transaction, the user (or their wallet software) constructs a UserOperation. This data structure encapsulates the intended action (e.g., calling a dApp function, sending tokens), specifies who will pay for gas, includes a signature, and other necessary parameters. The data for this UserOp is signed according to the Smart Account's custom validation logic (e.g., by a Google key, multiple friends' signatures).

- **Step 2 (Off-Chain):** *UserOp Enters an "Alt-Mempool" - *
The signed UserOp is then sent to a separate, alternative mempool specifically designed for UserOperations. This alt-mempool is distinct from Ethereum's standard transaction mempool. Specialized nodes, often referred to as "Bundlers," monitor this alt-mempool for incoming UserOps.

- **Step 3 (On-Chain):** *Bundlers Process UserOps - *
Bundlers select UserOps from the alt-mempool, often bundling multiple UserOps together. They then submit these bundled UserOps as a single, standard Ethereum transaction to a global, singleton smart contract known as the EntryPoint Contract. The Bundler typically pays the L1 gas fees for this encompassing transaction and is subsequently reimbursed, usually from the Smart Account or a Paymaster.

- **Step 4 (On-Chain):** *EntryPoint Contract Orchestrates Validation and Execution - *
The EntryPoint contract is central to the EIP-4337 flow. Upon receiving UserOps from a Bundler:

    - It first calls the validateUserOp function on the target Smart Account for each UserOp. This function contains the custom logic to verify the UserOp's signature and other conditions.

    - If validateUserOp succeeds, indicating the UserOp is valid according to the Smart Account's rules, the EntryPoint contract then proceeds to call an execute (or similarly named) function on the Smart Account.

The execute function within the Smart Account then performs the actual intended operation, such as interacting with another dApp or transferring tokens.

# Optional Components in EIP-4337

Paymasters: These are smart contracts designed to sponsor gas fees for UserOps. If a Paymaster is involved and agrees to cover the costs, users can experience gasless transactions from their perspective. The EntryPoint contract interacts with Paymasters during the UserOp processing.

Signature Aggregators: These contracts allow for the bundling of multiple cryptographic signatures into a single, more compact signature. This can lead to gas savings, particularly when many UserOps with similar signature schemes are batched together, though they are less common in the basic flow.

# Benefits and Use Cases of EIP-4337

The EIP-4337 standard unlocks numerous advantages:

- **Gasless Transactions:** Users do not necessarily need ETH in their Smart Account if a Paymaster is configured to cover transaction fees.

- **Custom Security Models:** Moving beyond simple private key security, AA enables social recovery mechanisms, multi-factor authentication, and other sophisticated security setups.

- **Enhanced User Experience (UX):** Onboarding can be simplified. Users might not need to manage complex seed phrases if alternative validation methods (like biometric or social logins) are implemented.

- **Programmable Wallets:** Features like daily spending limits, whitelisting approved interaction addresses, and parental controls become natively programmable at the account level.

# Transitioning to zkSync Account Abstraction
While EIP-4337 provides a robust framework for Account Abstraction on Ethereum, its reliance on an alt-mempool, external Bundlers, and the EntryPoint contract introduces a degree of complexity to the overall architecture.

# zkSync's Native Approach

zkSync, as a Layer 2 scaling solution, has taken a different path by building Account Abstraction natively into its protocol level. This fundamentally changes and simplifies how AA is handled.

- **Key Distinction:** On zkSync, there is no requirement for a separate alt-mempool or external Bundler entities in the same way EIP-4337 mandates them for Ethereum. The zkSync sequencer and its underlying protocol are inherently designed to manage AA transactions.

- **Transaction Type 113:** To interact with a Smart Account on zkSync, users (or their wallets) send a special transaction of Type 113. This type signals to the zkSync network that the transaction originates from or targets a Smart Account and requires AA logic to be processed.

- **Combined Mempool:** zkSync effectively features a "combined mempool." The distinction between a standard mempool and an AA-specific alt-mempool dissolves. The native protocol understands how to route and process Type 113 transactions alongside regular transactions.

# The zkSync AA Flow

1. A user (e.g., via a wallet like MetaMask configured for zkSync) initiates and sends a Type 113 transaction directly to the zkSync network.

2. This transaction specifies the from address as the Smart Account address.

3. The zkSync protocol itself, upon receiving this Type 113 transaction, directly handles calling the appropriate validation logic defined within the target Smart Account.

4. If the Smart Account's validation logic confirms the transaction's validity, the transaction is then executed.

5. Paymaster functionality is also natively supported within zkSync's AA model, allowing for sponsored transactions.

6. This native integration aims to provide a more streamlined and potentially more efficient AA experience compared to the layered approach of EIP-4337 on Ethereum L1.

# Understanding zkSync Native Account Abstraction: Setup and Core Concepts

This project introduces the fundamentals of zkSync's native Account Abstraction (AA) and guides you through setting up your development environment to build a minimal account abstraction contract. Unlike Ethereum's ERC-4337, zkSync integrates AA directly into its protocol, offering a streamlined and efficient approach.

# zkSync Native Account Abstraction vs. Ethereum ERC-4337: Key Differences and Advantages

zkSync's native implementation of Account Abstraction presents several key distinctions and benefits when compared to Ethereum's ERC-4337 standard:

- **No Alternative Mempool:** Transactions intended for account abstraction contracts are sent directly to the standard zkSync mempool. This eliminates the need for a separate mempool (alt-mempool) that ERC-4337 relies on.

- **No Central EntryPoint.sol Contract:** In zkSync, transactions are routed directly to your specific account contract. This removes the EntryPoint.sol contract, which acts as a central coordinator in the ERC-4337 architecture, thereby simplifying the transaction flow.

- **Simplified Transaction Flow:**

    - A user, interacting via a wallet like Metamask, signs a transaction (specifically, a TxType: 113 transaction).

    - This signed message is broadcast to the zkSync network.

    - The network processes this message, which ultimately results in calling functions on "Your Account" – your custom smart contract.

    - "Your Account" can then initiate interactions with other decentralized applications (DApps, e.g., Dapp.sol).

    - Optional components, such as Signature Aggregators and Paymasters, can still be integrated into this flow.

- **Gasless Transactions from the User's Initial Perspective:**

    - When a user initiates an action, such as deploying a contract using Remix on zkSync, they are presented with a "Signature request" for a TxType: 113 transaction, rather than a standard transaction confirmation prompt that requests immediate gas payment.

    - The user signs this data, but they do not pay gas at this specific moment.

    - The signed data is transmitted to a zkSync Era node.

    - A node, or a relayer/bundler, then executes the transaction (e.g., deploys the contract).

    - Gas fees are paid during this execution step. However, these fees can be covered by a paymaster or deducted from the user's account by the system after the transaction is processed. This abstracts the immediate gas payment away from the user for certain operations, enhancing the user experience.


# Debug
```bash
forge test --debug testEntryPointCanExecuteCommands -vvv

forge script script/DeployMinimal.s.sol --rpc-url $ARBITRUM_RPC_URL --account smallmoney --broadcast --verify

forge script script/SendPackedUserOp.s.sol --rpc-url $ARBITRUM_RPC_URL --account smallmoney --broadcast -vvv

forge test --mt testZkValidateTransaction --zksync --system-mode=true
```

## Foundry

**Foundry is a blazing fast, portable and modular toolkit for Ethereum application development written in Rust.**

Foundry consists of:

- **Forge**: Ethereum testing framework (like Truffle, Hardhat and DappTools).
- **Cast**: Swiss army knife for interacting with EVM smart contracts, sending transactions and getting chain data.
- **Anvil**: Local Ethereum node, akin to Ganache, Hardhat Network.
- **Chisel**: Fast, utilitarian, and verbose solidity REPL.

## Documentation

https://book.getfoundry.sh/

## Usage

### Build

```shell
$ forge build
```

### Test

```shell
$ forge test
```

### Format

```shell
$ forge fmt
```

### Gas Snapshots

```shell
$ forge snapshot
```

### Anvil

```shell
$ anvil
```

### Deploy

```shell
$ forge script script/Counter.s.sol:CounterScript --rpc-url <your_rpc_url> --private-key <your_private_key>
```

### Cast

```shell
$ cast <subcommand>
```

### Help

```shell
$ forge --help
$ anvil --help
$ cast --help
```
