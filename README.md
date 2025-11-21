# Temporal Vault Access Protocol

A decentralized smart contract for managing time-based resource allocations with built-in reimbursement capabilities, deployed on the Stacks blockchain using Clarity.

## Overview

The Temporal Vault Access Protocol enables users to reserve vault chambers for specified time periods by paying upfront. Users can terminate their allocation early and receive proportional reimbursements for unused time. The protocol administrator manages chamber initialization and fee structures.

## Key Features

- **Time-Based Reservations**: Reserve vault chambers for customizable time periods (cycles)
- **Flexible Pricing**: Configurable tariff rates per cycle
- **Early Termination Refunds**: Automatic reimbursement calculation for unused time
- **Allocation Extensions**: Extend existing reservations without losing your chamber
- **Revenue Tracking**: Complete audit trail of all allocations and proceeds
- **Multi-Chamber Support**: Protocol administrator can initialize unlimited chambers

## Core Functionality

### For Accessors (Users)

#### 1. Commence Allocation
Reserve a vault chamber for a specified timespan:
```clarity
(commence-allocation chamber-id timespan)
```
- **Parameters**: Chamber ID, duration in cycles
- **Payment**: Automatic calculation (tariff × timespan)
- **Returns**: Allocation ID, expenditure amount, expiration time

#### 2. Terminate Allocation
End your reservation and free the chamber:
```clarity
(terminate-allocation)
```
- Marks allocation as inactive
- Releases chamber for others to use
- No refund unless using `request-reimbursement`

#### 3. Request Reimbursement
Terminate early and receive refund for unused time:
```clarity
(request-reimbursement)
```
- Calculates proportional refund based on elapsed vs. total time
- Automatically transfers STX back to accessor
- Records transaction in reimbursement ledger
- Reduces total protocol proceeds accordingly

#### 4. Prolong Allocation
Extend your current reservation:
```clarity
(prolong-allocation supplementary-timespan)
```
- Extends expiration time
- Charges additional amount based on extension duration
- Maintains same chamber assignment

### For Protocol Administrator

#### 1. Set Tariff
Update the cost per cycle:
```clarity
(set-tariff new-tariff)
```
- Default: 1,000,000 microSTX (1 STX) per cycle

#### 2. Set Timespan Boundaries
Configure minimum and maximum allocation durations:
```clarity
(set-timespan-boundaries minimum maximum)
```
- Default: 1-24 cycles

#### 3. Initialize Chamber
Add new chambers to the protocol:
```clarity
(initialize-chamber chamber-id)
```
- Creates new reservable chamber
- Sets initial state as unreserved

#### 4. Extract Proceeds
Withdraw accumulated revenue:
```clarity
(extract-proceeds amount)
```
- Administrator-only function
- Transfers STX from contract to administrator wallet

## Read-Only Functions

Query contract state without transactions:

- `(get-tariff-per-cycle)` - Current pricing
- `(get-allocation accessor)` - User's active allocation details
- `(get-chamber-status chamber-id)` - Chamber availability
- `(get-cumulative-proceeds)` - Total revenue collected
- `(get-cumulative-allocations)` - Total allocations created
- `(calculate-expenditure timespan)` - Cost preview
- `(calculate-reimbursement accessor)` - Potential refund amount
- `(get-reimbursement-ledger accessor allocation-id)` - Past refund records

## Data Structures

### Vault Allocations
Tracks each user's reservation:
- `chamber-id`: Reserved chamber number
- `initiation-time`: Start block height
- `expiration-time`: End block height
- `remitted-amount`: Total paid (microSTX)
- `is-engaged`: Active status

### Vault Chambers
Tracks chamber availability:
- `is-reserved`: Occupied status
- `reserved-by`: Current accessor (if any)

### Reimbursement Ledger
Historical refund records:
- `reimbursement-amount`: STX returned
- `reimbursement-time`: Block height of refund
- `original-remittance`: Initial payment

## Error Codes

- `u100` - Administrator-only function
- `u101` - Allocation or chamber not found
- `u102` - Already engaged (active allocation exists or chamber occupied)
- `u103` - Insufficient payment
- `u104` - Allocation already terminated
- `u105` - Invalid timespan (outside boundaries)
- `u106` - No reimbursement available
- `u107` - Transfer failed

## Example Usage Flow

1. **Administrator Setup**
   ```clarity
   (initialize-chamber u1)
   (initialize-chamber u2)
   (set-tariff u1000000)
   ```

2. **User Reserves Chamber**
   ```clarity
   (commence-allocation u1 u5) ;; Chamber 1 for 5 cycles
   ;; Pays 5,000,000 microSTX (5 STX)
   ```

3. **User Exits Early**
   ```clarity
   ;; After 2 cycles have passed
   (request-reimbursement)
   ;; Receives ~3 STX refund (3 cycles unused)
   ```

4. **Or User Extends**
   ```clarity
   (prolong-allocation u3) ;; Add 3 more cycles
   ;; Pays additional 3 STX
   ```

## Security Features

- **Ownership Controls**: Critical functions restricted to protocol administrator
- **Single Allocation Limit**: Users can only have one active allocation
- **Chamber Lock**: Prevents double-booking
- **Proportional Refunds**: Fair reimbursement based on actual usage
- **Immutable History**: All transactions recorded on-chain

## Technical Details

- **Blockchain**: Stacks
- **Language**: Clarity
- **Time Unit**: Block height (cycles)
- **Currency**: STX (in microSTX: 1 STX = 1,000,000 microSTX)

## Deployment Notes

- Contract deployer automatically becomes protocol administrator
- Initialize chambers before users can commence allocations
- Set appropriate timespan boundaries based on use case
- Monitor cumulative proceeds for revenue tracking
