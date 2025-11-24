# EnviroMint Protocol

A secure asset locking protocol for the Stacks blockchain that enables users to lock paired assets and receive proportional custody certificates representing their ownership.

## Overview

EnviroMint is a decentralized protocol that allows users to deposit paired assets into secure vaults and receive certificates that represent their proportional ownership. The protocol implements an automated market maker-like mechanism where liquidity providers earn custody certificates based on their contribution to the vault's asset pools.

## Key Features

- **Paired Asset Vaults**: Lock two different assets together in secure vaults
- **Custody Certificates**: Receive transferable certificates representing proportional vault ownership
- **Automated Pricing**: Dynamic certificate issuance based on current vault ratios
- **Slippage Protection**: Built-in minimum output parameters to protect against unfavorable rates
- **Fee System**: Configurable custody fees (default 0.3%) collected on deposits
- **Admin Controls**: Pause functionality and vault management for emergency situations
- **Deposit History**: Complete on-chain tracking of all deposit transactions

## Architecture

### Core Components

1. **Vaults**: Store paired assets with tracking for locked amounts and total certificates
2. **Certificates**: Represent proportional ownership of vault assets
3. **Fee System**: Percentage-based fees on deposits sent to reserve wallet
4. **Counter System**: Incremental vault IDs for easy tracking

### Data Structures

**Secure Vaults**
- `vault-id`: Unique identifier
- `primary-asset`: First asset principal
- `secondary-asset`: Second asset principal
- `primary-locked`: Amount of primary asset locked
- `secondary-locked`: Amount of secondary asset locked
- `total-certificates`: Total certificates in circulation
- `active`: Vault status flag

**Holder Certificates**
- Maps holder addresses to their certificate balances per vault

**Deposit History**
- Complete audit trail of deposits with timestamps and amounts

## How It Works

### 1. Vault Creation

The contract owner creates a new vault specifying two asset principals:

```clarity
(create-vault primary-asset-principal secondary-asset-principal)
```

### 2. Vault Initialization

The first liquidity provider initializes the vault with both assets:

```clarity
(initialize-vault vault-id primary-amount secondary-amount)
```

Initial certificates issued: `primary-amount × secondary-amount`

### 3. Locking Assets

Subsequent users lock assets and receive certificates proportional to their contribution:

```clarity
(lock-assets vault-id deposit-amount min-certificates-out)
```

**Calculation Process:**
1. Apply custody fee (default 0.3%)
2. Split remaining amount equally between assets
3. Calculate certificates based on minimum of the two portions relative to vault ratios

**Formula:**
```
certificates = (min(primary-portion, secondary-portion) × total-certificates) / max(primary-locked, secondary-locked)
```

### 4. Unlocking Assets

Certificate holders can redeem their certificates for underlying assets:

```clarity
(unlock-assets vault-id certificates-to-redeem min-amount-out)
```

Users receive proportional amounts of both assets based on their certificate share.

## Constants and Error Codes

### Error Codes
- `u100`: Owner-only operation
- `u101`: Invalid amount
- `u102`: Insufficient balance
- `u103`: Vault not found
- `u104`: Slippage exceeded
- `u105`: Invalid token
- `u106`: Already initialized
- `u107`: Not initialized
- `u108`: Transfer failed

### Default Settings
- **Custody Fee**: 0.3% (30 basis points)
- **Reserve Wallet**: Contract owner address
- **Initial State**: Active, not paused

## Public Functions

### User Functions

#### `lock-assets`
Deposit assets into a vault and receive certificates.

**Parameters:**
- `vault-id`: Target vault ID
- `deposit-amount`: Total amount to deposit
- `min-certificates-out`: Minimum certificates to receive (slippage protection)

**Returns:** Number of certificates issued

#### `unlock-assets`
Redeem certificates for underlying assets.

**Parameters:**
- `vault-id`: Target vault ID
- `certificates-to-redeem`: Number of certificates to burn
- `min-amount-out`: Minimum total assets to receive (slippage protection)

**Returns:** Total amount of assets returned

### Admin Functions

#### `create-vault`
Create a new vault with paired assets.

**Parameters:**
- `primary-asset`: First asset principal
- `secondary-asset`: Second asset principal

**Returns:** Success boolean

#### `initialize-vault`
Initialize a newly created vault with initial liquidity.

**Parameters:**
- `vault-id`: Vault to initialize
- `primary-amount`: Initial primary asset amount
- `secondary-amount`: Initial secondary asset amount

**Returns:** Initial certificates issued

#### `set-custody-fee`
Update the custody fee rate (max 10%).

**Parameters:**
- `new-fee`: Fee in basis points (e.g., 30 = 0.3%)

#### `set-reserve-wallet`
Change the reserve wallet receiving fees.

**Parameters:**
- `new-wallet`: New wallet principal

#### `toggle-pause`
Pause or unpause the contract.

**Returns:** Current pause state

#### `deactivate-vault`
Permanently deactivate a vault.

**Parameters:**
- `vault-id`: Vault to deactivate

## Read-Only Functions

- `get-custody-fee-rate`: Returns current fee rate
- `get-reserve-wallet`: Returns reserve wallet address
- `get-total-deposits`: Returns total number of deposits
- `is-paused`: Returns contract pause state
- `get-vault`: Returns vault details by ID
- `get-holder-certificates`: Returns certificate balance for a holder
- `get-vault-count`: Returns total number of vaults created
- `get-deposit-history`: Returns deposit transaction details
- `calculate-certificate-amount`: Preview certificates for a deposit amount

## Security Features

1. **Owner-Only Admin Functions**: Critical operations restricted to contract owner
2. **Pause Mechanism**: Emergency pause to halt all user operations
3. **Slippage Protection**: Minimum output parameters prevent sandwich attacks
4. **Vault Activation**: Deactivate compromised or deprecated vaults
5. **Amount Validation**: All operations validate non-zero positive amounts
6. **Balance Checks**: Ensures sufficient certificates before redemption

## Use Cases

- **Liquidity Provision**: Provide paired asset liquidity and earn proportional ownership
- **Asset Custody**: Secure storage of paired assets with proof of ownership
- **Portfolio Management**: Bundle correlated assets together
- **Collateral Vaults**: Lock paired collateral for lending protocols
- **Treasury Management**: DAO treasuries managing paired asset positions

## Example Workflow

```clarity
;; 1. Owner creates a vault for STX/USDA pair
(create-vault 'SP...STX 'SP...USDA)

;; 2. First user initializes with 1000 STX and 1000 USDA
(initialize-vault u1 u1000000000 u1000000000)
;; Receives 1,000,000,000,000,000,000 certificates

;; 3. Second user locks 500 total (becomes 250 STX, 250 USDA after split)
(lock-assets u1 u500000000 u200000000)
;; Receives proportional certificates

;; 4. User redeems certificates for underlying assets
(unlock-assets u1 u100000000 u0)
;; Receives proportional STX and USDA back
```

## Development

### Prerequisites
- Clarity smart contract knowledge
- Stacks blockchain development environment
- Understanding of AMM mechanics

### Testing Considerations
- Test vault initialization with various ratios
- Verify certificate calculations with edge cases
- Test slippage protection under different conditions
- Validate admin functions and access controls
- Test pause/unpause functionality

## Limitations

- **No Direct Asset Transfers**: Contract assumes external token transfer handling
- **Fixed Split Ratio**: Deposits are always split 50/50 between assets
- **No Yield Generation**: Locked assets don't generate additional yield
- **Owner Centralization**: Admin functions controlled by single owner
- **No Upgrade Path**: Contract immutability after deployment

## Future Enhancements

- Multi-signature admin controls
- Configurable split ratios per deposit
- Yield farming integration
- Time-locked vaults
- Certificate staking mechanisms
- Governance token integration
- Emergency withdrawal mechanisms