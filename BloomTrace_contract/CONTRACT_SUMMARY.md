# BloomTrace Smart Contract

## Overview
BloomTrace is a Clarity smart contract for the Stacks blockchain that tokenizes flower cultivation data, securing on-chain freshness metrics and verifiable sourcing proofs.

## Features

### 1. NFT-Based Batch Tracking
- Each flower batch is represented as a unique NFT (Non-Fungible Token)
- Tracks complete cultivation lifecycle from planting to harvest
- Supports ownership transfer with automatic checkpoint logging

### 2. Freshness Metrics
- Real-time freshness status calculation based on blockchain height
- Four freshness levels:
  - **Excellent**: ≤144 blocks (~24 hours)
  - **Good**: ≤288 blocks (~48 hours)
  - **Fair**: ≤432 blocks (~72 hours)
  - **Expired**: >432 blocks
- Quality scoring system (0-100)
- Temperature zone tracking (cold, cool, ambient)

### 3. Supply Chain Checkpoints
- Immutable record of every step in the supply chain
- Tracks actor, location, timestamp, action, and notes
- Automatic checkpoint creation on key events (harvest, transfer)
- Unlimited checkpoints per batch

### 4. Verification System
- Store cryptographic hashes of certification documents
- Optional lab reports and photo evidence
- Authorized verifier system for third-party validation
- Only contract owner can authorize/revoke verifiers

### 5. Data Captured Per Batch
- Grower information (principal address)
- Flower type and variety
- Quantity
- Cultivation start and harvest timestamps
- Geographic location
- Certification type
- Finalization status

## Main Functions

### Public Functions

#### `create-batch`
Initializes a new flower batch with cultivation data.
- Parameters: flower-type, variety, quantity, location, certification, temperature-zone
- Returns: new batch ID
- Mints NFT to caller

#### `record-harvest`
Records harvest completion and finalizes the batch.
- Parameters: batch-id, final-quantity
- Only callable by batch grower
- Sets harvest timestamp for freshness tracking

#### `add-checkpoint`
Adds supply chain event to batch history.
- Parameters: batch-id, action, location, notes
- Callable by grower or contract owner
- Updates freshness last-checkpoint

#### `update-freshness`
Updates freshness metrics for a batch.
- Parameters: batch-id, temperature-zone, quality-score
- Only callable by batch grower

#### `add-verification-proof`
Adds cryptographic proof hashes for verification.
- Parameters: batch-id, certification-hash, lab-report-hash, photo-hash
- Callable by grower or authorized verifiers

#### `transfer-batch`
Transfers batch ownership to new principal.
- Parameters: batch-id, new-owner
- Transfers NFT ownership
- Creates automatic checkpoint

#### `authorize-verifier` / `revoke-verifier`
Admin functions to manage authorized verifiers.
- Only callable by contract owner

### Read-Only Functions

#### `get-batch`
Returns complete batch information.

#### `get-freshness`
Returns freshness record for a batch.

#### `get-freshness-status`
Calculates and returns current freshness status with quality score.

#### `get-checkpoint`
Returns specific checkpoint by index.

#### `get-checkpoint-count`
Returns total number of checkpoints for a batch.

#### `get-verification-proof`
Returns verification proof hashes.

#### `get-batch-owner`
Returns current owner of batch NFT.

#### `is-authorized-verifier`
Checks if a principal is an authorized verifier.

## Error Codes
- `u100`: Owner only operation
- `u101`: Batch not found
- `u102`: Already exists
- `u103`: Unauthorized
- `u104`: Invalid data
- `u105`: Batch already finalized

## Compilation Status
✅ Contract compiles successfully with Clarinet
- Clarity Version: 3
- Warnings: 12 (informational only, about unchecked data)
- Errors: 0

## Use Cases
1. **Flower Growers**: Track cultivation, prove authenticity, maintain quality records
2. **Distributors**: Verify source, monitor freshness, track chain of custody
3. **Retailers**: Confirm freshness, validate certifications, build consumer trust
4. **Consumers**: Verify product origin, check freshness status, view complete history
5. **Certifying Bodies**: Provide third-party verification proofs

## Security Features
- Owner-only administrative functions
- Authorization checks on all state-changing operations
- Immutable historical records
- NFT-based ownership with standard transfer semantics
- Finalization prevents modification of harvested batches

