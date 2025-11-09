# Autonomous Delivery Network Protocol Contract

A decentralized logistics platform enabling trustless coordination between autonomous delivery vehicles and customers, with integrated payment escrow, real-time tracking, and fleet optimization on the Stacks blockchain.

## Overview

The Autonomous Delivery Network Protocol is a smart contract written in Clarity for the Stacks blockchain. It facilitates a decentralized marketplace for package delivery services using autonomous vehicles (drones, trucks, and robots). The protocol handles the complete delivery lifecycle from package creation to final delivery, with secure escrow payments and real-time tracking.

## Features

### Core Functionality

- **Package Management**: Create delivery requests with pickup/delivery coordinates, weight, dimensions, and declared value
- **Payment Escrow**: Automatic escrow of delivery and insurance fees with secure release upon successful delivery
- **Vehicle Fleet Registry**: Register and manage autonomous vehicles with type, capacity, and location tracking
- **Route Optimization**: Create multi-stop delivery routes with waypoint navigation
- **Real-time Status Updates**: Track package and vehicle status through the entire delivery lifecycle
- **Customer Profiles**: Maintain delivery preferences and reputation scores
- **Operator Management**: Fleet operator accounts with earnings tracking and performance metrics
- **Platform Analytics**: Daily and aggregate metrics for platform monitoring

### Package Lifecycle States

- Awaiting Pickup
- Picked Up
- In Transit
- Out for Delivery
- Successfully Delivered
- Delivery Failed
- Order Cancelled

### Vehicle Types

- Drone (Type 0)
- Truck (Type 1)
- Robot (Type 2)

## Architecture

### Smart Contract Structure

```
autonomous-delivery-network.clar
├── Constants (Error codes, status codes, system limits)
├── Data Variables (System state, counters)
├── Data Maps
│   ├── packages
│   ├── vehicles
│   ├── routes
│   ├── payment-escrow
│   ├── customer-accounts
│   ├── fleet-operators
│   └── daily-analytics
├── Private Functions (Validation, calculations)
├── Public Functions (User-facing operations)
└── Read-only Functions (Query operations)
```

### Key Components

**Package System**: Handles creation, tracking, and status updates for delivery packages with complete metadata including dimensions, weight, and special instructions.

**Vehicle Management**: Registry system for autonomous vehicles with location tracking, capacity management, battery monitoring, and operational status.

**Route Planning**: Multi-package route creation with waypoint optimization and distance calculation for efficient delivery planning.

**Payment Processing**: Escrow system that holds customer payments and releases funds to operators upon successful delivery, with platform fee collection.

**Analytics Engine**: Tracks platform-wide metrics including success rates, delivery times, and revenue generation.

## Installation

### Prerequisites

- Clarinet CLI installed
- Stacks wallet configured
- Node.js (for testing scripts)

### Setup

```bash
# Clone the repository
git clone https://github.com/your-org/autonomous-delivery-network
cd autonomous-delivery-network

# Install dependencies
clarinet integrate

# Run tests
clarinet test

# Check contract
clarinet check
```

## Usage

### Creating a Package Delivery

```clarity
(contract-call? .autonomous-delivery-network create-package-delivery
  'ST1RECIPIENT-ADDRESS
  { latitude: 40748817, longitude: -73985428 }  ;; Pickup coordinates
  { latitude: 40758896, longitude: -73985130 }  ;; Delivery coordinates
  u5000                                          ;; Weight in grams
  { length-cm: u30, width-cm: u20, height-cm: u15 }
  u1000                                          ;; Declared value (microSTX)
  u1000                                          ;; Pickup deadline (block height)
  u2000                                          ;; Delivery deadline (block height)
  "Handle with care"                             ;; Special instructions
)
```

### Registering a Vehicle

```clarity
(contract-call? .autonomous-delivery-network register-vehicle
  u0                                             ;; Vehicle type (drone)
  { latitude: 40748817, longitude: -73985428 }  ;; Starting location
  u50000                                         ;; Max capacity (grams)
  'ST1OPERATOR-ADDRESS                           ;; Operator address
)
```

### Creating a Delivery Route

```clarity
(contract-call? .autonomous-delivery-network create-delivery-route
  u1                                             ;; Vehicle ID
  (list u1 u2 u3)                               ;; Package IDs
  (list 
    { latitude: 40748817, longitude: -73985428 }
    { latitude: 40758896, longitude: -73985130 }
    { latitude: 40768975, longitude: -73995245 }
  )                                              ;; Waypoints
)
```

### Updating Package Status

```clarity
(contract-call? .autonomous-delivery-network update-package-status
  u1                                             ;; Package ID
  u4                                             ;; New status (delivered)
)
```

## Contract Functions

### Public Functions

#### Package Operations

- `create-package-delivery`: Create a new delivery request with escrow payment
- `update-package-status`: Update package status through delivery lifecycle
- `refund-package-payment`: Issue refund for failed/cancelled deliveries

#### Vehicle Operations

- `register-vehicle`: Add new autonomous vehicle to fleet
- `update-vehicle-location`: Update vehicle GPS coordinates
- `update-vehicle-status`: Update operational status and battery level
- `schedule-vehicle-maintenance`: Put vehicle in maintenance mode
- `complete-vehicle-maintenance`: Return vehicle to active service
- `batch-update-vehicle-locations`: Update multiple vehicles in one transaction

#### Route Operations

- `create-delivery-route`: Plan optimized multi-stop route
- `start-route-execution`: Begin active delivery route
- `complete-route-execution`: Mark route as completed
- `emergency-cancel-route`: Admin function to cancel active route

#### Account Management

- `set-delivery-preferences`: Update customer delivery time windows
- `record-daily-analytics`: Store daily platform metrics (admin only)
- `set-platform-fee`: Update platform commission rate (admin only)
- `withdraw-platform-fees`: Withdraw accumulated fees (admin only)

### Read-only Functions

#### Information Retrieval

- `get-package-info`: Retrieve complete package details
- `get-vehicle-info`: Retrieve vehicle information
- `get-route-info`: Retrieve route details
- `get-customer-profile`: Get customer account data
- `get-operator-profile`: Get fleet operator data
- `get-escrow-status`: Check payment escrow status
- `get-daily-analytics`: Retrieve daily metrics

#### Platform Statistics

- `get-platform-statistics`: Overall platform metrics
- `get-aggregate-platform-metrics`: Comprehensive system stats
- `estimate-delivery-cost`: Calculate delivery fee estimate

#### Query Operations

- `search-vehicles-by-region`: Find vehicles in geographic area
- `is-vehicle-available-in-region`: Check vehicle availability
- `get-packages-by-status`: Count packages by status
- `has-package-status`: Check if package has specific status
- `get-customer-activity`: Customer activity summary
- `is-package-sender`: Verify sender address
- `is-package-recipient`: Verify recipient address

## Data Structures

### Package Structure

```clarity
{
  sender: principal,
  recipient: principal,
  pickup-location: { latitude: int, longitude: int },
  delivery-location: { latitude: int, longitude: int },
  weight-grams: uint,
  dimensions: { length-cm: uint, width-cm: uint, height-cm: uint },
  declared-value-stx: uint,
  delivery-fee-stx: uint,
  insurance-fee-stx: uint,
  current-status: uint,
  assigned-vehicle-id: (optional uint),
  assigned-route-id: (optional uint),
  created-at-block: uint,
  pickup-deadline-block: uint,
  delivery-deadline-block: uint,
  completed-at-block: (optional uint),
  special-instructions: (string-ascii 256)
}
```

### Vehicle Structure

```clarity
{
  vehicle-type: uint,
  current-location: { latitude: int, longitude: int },
  max-capacity-grams: uint,
  current-load-grams: uint,
  battery-level-percent: uint,
  operational-status: uint,
  operator: principal,
  last-maintenance-block: uint,
  total-deliveries-completed: uint,
  performance-rating: uint
}
```

### Route Structure

```clarity
{
  vehicle-id: uint,
  package-ids: (list 50 uint),
  waypoints: (list 50 { latitude: int, longitude: int }),
  total-distance-meters: uint,
  estimated-duration-blocks: uint,
  actual-duration-blocks: (optional uint),
  route-cost-stx: uint,
  route-status: uint,
  created-at-block: uint,
  started-at-block: (optional uint),
  completed-at-block: (optional uint)
}
```

## Security Considerations

### Known Issues and Mitigations

**Payment Flow Security**: The contract implements escrow patterns but should be audited for reentrancy vulnerabilities before mainnet deployment.

**Access Control**: Critical functions use owner and operator checks. Ensure proper key management for operator accounts.

**Arithmetic Operations**: Large values in fee calculations may cause overflow. Input validation limits are enforced but should be tested thoroughly.

**Coordinate Validation**: Geographic coordinates use Manhattan distance approximation. Consider more accurate distance calculations for production use.

### Best Practices

- Always verify package and vehicle IDs exist before operations
- Ensure sufficient STX balance before creating packages
- Operators should maintain vehicle battery levels above minimum thresholds
- Monitor deadline blocks to avoid expired deliveries
- Regularly review platform analytics for anomalies

## Testing

### Unit Tests

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/package-operations.test.ts
```

### Test Coverage

- Package creation and lifecycle management
- Vehicle registration and status updates
- Route creation and execution
- Payment escrow and release
- Access control and authorization
- Input validation and error handling
- Analytics and metrics calculation

### Example Test

```typescript
Clarinet.test({
  name: "Can create package delivery with valid parameters",
  async fn(chain: Chain, accounts: Map<string, Account>) {
    const deployer = accounts.get("deployer")!;
    const recipient = accounts.get("wallet_1")!;
    
    let block = chain.mineBlock([
      Tx.contractCall(
        "autonomous-delivery-network",
        "create-package-delivery",
        [
          types.principal(recipient.address),
          types.tuple({
            latitude: types.int(40748817),
            longitude: types.int(-73985428)
          }),
          // ... other parameters
        ],
        deployer.address
      )
    ]);
    
    block.receipts[0].result.expectOk().expectUint(1);
  }
});
```

## Deployment

### Testnet Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Verify deployment
clarinet console --testnet
```

### Mainnet Deployment

```bash
# Deploy to mainnet (requires funded deployer account)
clarinet deploy --mainnet

# Initialize contract owner
# Set platform fee
# Register initial vehicles
```

### Post-Deployment Configuration

1. Set platform fee basis points (default: 250 = 2.5%)
2. Register authorized fleet operators
3. Deploy initial vehicle fleet
4. Configure monitoring and analytics
5. Set up event listeners for status updates

## System Limits

- Maximum package value: 1,000,000,000 microSTX
- Maximum weight: 100,000 grams (100 kg)
- Maximum dimension: 10,000 cm (100 meters)
- Maximum packages per route: 50
- Maximum waypoints per route: 50
- Maximum vehicles per operator: 10
- Platform fee range: 0-10% (0-1000 basis points)

## Error Codes

- `u100`: Unauthorized access
- `u101`: Package not found
- `u102`: Invalid status transition
- `u103`: Insufficient payment funds
- `u104`: Duplicate transaction
- `u105`: Invalid coordinates
- `u106`: Vehicle unavailable
- `u107`: Vehicle not registered
- `u108`: Route not found
- `u109`: Invalid capacity
- `u110`: Deadline expired
- `u111`: Invalid parameters
- `u112`: Amount too large
- `u113`: Invalid dimensions