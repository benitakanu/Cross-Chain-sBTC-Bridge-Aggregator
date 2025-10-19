# Cross-Chain sBTC Bridge Aggregator

A robust Clarity smart contract for managing cross-chain sBTC transfers with multi-route support, liquidity aggregation, and fee management on the Stacks blockchain.

## Overview

The sBTC Bridge Aggregator enables secure, efficient cross-chain sBTC transfers by aggregating liquidity across multiple bridge routes. It provides route management, liquidity provisioning, transaction tracking, and emergency pause capabilities.

## Key Features

- **Multi-Route Support**: Initialize and manage multiple bridge routes to different chains
- **Liquidity Aggregation**: Providers can add/withdraw liquidity with configurable limits
- **Fee Management**: Customizable fees per route (in basis points)
- **Transaction Tracking**: Complete audit trail with status management (pending → confirmed → completed)
- **Emergency Controls**: Owner can pause/resume routes and confirm transactions
- **Input Validation**: All parameters validated to prevent unchecked data usage
- **Error Handling**: Comprehensive error codes for all failure scenarios

## Core Functions

| Function | Purpose |
|----------|---------|
| `initialize-route()` | Create a new bridge route with fee and liquidity settings |
| `add-liquidity()` | Provide sBTC liquidity to a route |
| `withdraw-liquidity()` | Withdraw provided liquidity from a route |
| `bridge-sbtc()` | Initiate a cross-chain sBTC transfer |
| `confirm-bridge()` | Confirm transaction status (owner only) |
| `toggle-bridge-pause()` | Pause/resume a route (owner only) |
| `get-route()` | Retrieve route information |
| `get-user-balance()` | Check user's sBTC balance |
| `get-bridge-stats()` | Get overall bridge statistics |

## Data Structures

**Routes Map**: Stores route configuration (name, destination, fee, liquidity limit, paused status)

**Liquidity Providers Map**: Tracks provider contributions per route

**Transactions Map**: Records all bridge transactions with status and timestamps

**User Balances Map**: Maintains user sBTC balances

## Error Codes

\`\`\`
u100 - ERR_UNAUTHORIZED: Not authorized (owner only)
u101 - ERR_ROUTE_EXISTS: Route already initialized
u102 - ERR_ROUTE_NOT_FOUND: Route does not exist
u103 - ERR_INSUFFICIENT_BALANCE: Insufficient sBTC balance
u104 - ERR_LIQUIDITY_LIMIT_EXCEEDED: Exceeds route liquidity cap
u105 - ERR_INSUFFICIENT_LIQUIDITY: Insufficient provider liquidity
u106 - ERR_ROUTE_PAUSED: Route is paused
u107 - ERR_INVALID_AMOUNT: Invalid amount (zero or negative)
u108 - ERR_TX_NOT_FOUND: Transaction not found
\`\`\`

## Quick Start

```clarity
;; 1. Initialize a bridge route
(contract-call? .sbtc-bridge-aggregator initialize-route
  u1 "Ethereum" "ethereum" u25 u1000000000)

;; 2. Add liquidity
(contract-call? .sbtc-bridge-aggregator add-liquidity u1 u100000000)

;; 3. Bridge sBTC
(contract-call? .sbtc-bridge-aggregator bridge-sbtc
  u1 u50000000 "0x742d35Cc6634C0532925a3b844Bc9e7595f42e")

;; 4. Confirm transaction (owner)
(contract-call? .sbtc-bridge-aggregator confirm-bridge
  "tx_abc123" "confirmed")
