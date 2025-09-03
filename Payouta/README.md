# Payouta Smart Contract

A decentralized Payouta processing system built on the Stacks blockchain, enabling automated claim submissions, assessments, and settlements with certified adjusters.

## Overview

This smart contract implements a comprehensive insurance claims management system that allows:
- Policyholders to submit insurance claims
- Certified adjusters to approve/deny claims
- Automated settlement processing
- Reserve fund management
- Comprehensive claim tracking and auditing

## Features

### Core Functionality
- **Claim Submission**: Policyholders can submit claims with incident descriptions
- **Adjuster System**: Certified adjusters can approve or deny submitted claims
- **Automated Settlement**: Approved claims are automatically settled from reserve funds
- **Time-based Processing**: Claims have assessment periods and automatic lapse functionality
- **Reserve Management**: Flexible contribution and emergency withdrawal systems

### Security Features
- Role-based access control for adjusters
- Minimum claim amount requirements
- Insufficient reserves protection
- Time-bound claim processing
- Comprehensive error handling

## Contract Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `ASSESSMENT-PERIOD` | 288 blocks (~48 hours) | Time window for claim assessment |
| `MIN-CLAIM-AMOUNT` | 5,000,000 µSTX (5 STX) | Minimum claimable amount |

## Claim Status Types

| Status | Value | Description |
|--------|-------|-------------|
| `SUBMITTED` | 0 | Claim has been submitted and awaiting assessment |
| `APPROVED` | 1 | Claim has been approved by an adjuster |
| `DENIED` | 2 | Claim has been denied by an adjuster |
| `PAID` | 3 | Claim has been settled and payment made |
| `LAPSED` | 4 | Claim assessment period has expired |

## Error Codes

| Error | Code | Description |
|-------|------|-------------|
| `ERR-UNAUTHORIZED-ACCESS` | 200 | User lacks required permissions |
| `ERR-INVALID-CLAIM-AMOUNT` | 201 | Claim amount is invalid or too low |
| `ERR-CLAIM-NOT-FOUND` | 202 | Specified claim ID does not exist |
| `ERR-CLAIM-ALREADY-SETTLED` | 203 | Claim has already been processed |
| `ERR-CLAIM-DEADLINE-PASSED` | 204 | Assessment period has expired |
| `ERR-INSUFFICIENT-RESERVES` | 205 | Not enough funds in reserve pool |
| `ERR-INVALID-CLAIM-STATUS` | 206 | Operation not valid for current claim status |
| `ERR-ALREADY-ASSESSED` | 207 | Claim has already been assessed |
| `ERR-ASSESSMENT-PERIOD-CLOSED` | 208 | Assessment period has ended |

## Public Functions

### Reserve Management

#### `contribute-reserves`
```clarity
(contribute-reserves (amount uint))
```
Allows users to contribute STX to the insurance reserve pool.

**Parameters:**
- `amount`: Amount of STX to contribute (in microSTX)

**Returns:** `(ok uint)` - Amount contributed

**Requirements:**
- Amount must be greater than 0

---

#### `emergency-withdrawal`
```clarity
(emergency-withdrawal (amount uint))
```
Allows the insurance provider to withdraw funds from reserves in emergencies.

**Parameters:**
- `amount`: Amount to withdraw (in microSTX)

**Returns:** `(ok uint)` - Amount withdrawn

**Requirements:**
- Only callable by insurance provider
- Sufficient reserves must be available

---

### Claim Lifecycle

#### `submit-claim`
```clarity
(submit-claim (claim-amount uint) (incident-description (string-ascii 256)))
```
Submit a new insurance claim.

**Parameters:**
- `claim-amount`: Requested claim amount (in microSTX)
- `incident-description`: Description of the incident (max 256 characters)

**Returns:** `(ok uint)` - Generated claim ID

**Requirements:**
- Claim amount must be at least `MIN-CLAIM-AMOUNT`
- Reserves must have sufficient funds to cover the claim

---

#### `approve-claim`
```clarity
(approve-claim (claim-id uint))
```
Approve a submitted claim for settlement.

**Parameters:**
- `claim-id`: ID of the claim to approve

**Returns:** `(ok bool)`

**Requirements:**
- Only callable by certified adjusters
- Claim must be in SUBMITTED status
- Assessment period must not have expired

---

#### `deny-claim`
```clarity
(deny-claim (claim-id uint))
```
Deny a submitted claim.

**Parameters:**
- `claim-id`: ID of the claim to deny

**Returns:** `(ok bool)`

**Requirements:**
- Only callable by certified adjusters
- Claim must be in SUBMITTED status
- Assessment period must not have expired

---

#### `settle-claim`
```clarity
(settle-claim (claim-id uint))
```
Process payment for an approved claim.

**Parameters:**
- `claim-id`: ID of the approved claim to settle

**Returns:** `(ok uint)` - Amount paid

**Requirements:**
- Claim must be in APPROVED status
- Sufficient reserves must be available

---

#### `mark-lapsed-claim`
```clarity
(mark-lapsed-claim (claim-id uint))
```
Mark a claim as lapsed if assessment period has expired.

**Parameters:**
- `claim-id`: ID of the claim to mark as lapsed

**Returns:** `(ok bool)`

**Requirements:**
- Claim must be in SUBMITTED status
- Assessment period must have expired

---

### Adjuster Management

#### `certify-adjuster`
```clarity
(certify-adjuster (new-adjuster principal))
```
Grant adjuster certification to a new user.

**Parameters:**
- `new-adjuster`: Principal address of the new adjuster

**Returns:** `(ok bool)`

**Requirements:**
- Only callable by insurance provider

---

#### `revoke-adjuster`
```clarity
(revoke-adjuster (adjuster principal))
```
Revoke adjuster certification from a user.

**Parameters:**
- `adjuster`: Principal address of the adjuster to revoke

**Returns:** `(ok bool)`

**Requirements:**
- Only callable by insurance provider

---

## Read-Only Functions

### Claim Information

#### `get-claim-details`
```clarity
(get-claim-details (claim-id uint))
```
Retrieve complete details for a specific claim.

#### `is-claim-lapsed`
```clarity
(is-claim-lapsed (claim-id uint))
```
Check if a claim's assessment period has expired.

#### `get-status-description`
```clarity
(get-status-description (status uint))
```
Get human-readable status description for a status code.

### User Information

#### `get-policyholder-record`
```clarity
(get-policyholder-record (holder principal))
```
Get comprehensive claim history for a policyholder.

#### `is-adjuster-certified`
```clarity
(is-adjuster-certified (user principal))
```
Check if a user is a certified adjuster.

### Contract State

#### `get-insurance-reserves`
```clarity
(get-insurance-reserves)
```
Get current reserve fund balance.

#### `get-total-claims-settled`
```clarity
(get-total-claims-settled)
```
Get total number of claims that have been settled.

#### `get-next-claim-id`
```clarity
(get-next-claim-id)
```
Get the next claim ID that will be assigned.

#### `get-insurance-provider`
```clarity
(get-insurance-provider)
```
Get the insurance provider's principal address.

## Usage Examples

### Basic Workflow

1. **Fund the Reserve Pool**
   ```clarity
   (contract-call? .insurance-claims contribute-reserves u10000000) ;; Contribute 10 STX
   ```

2. **Submit a Claim**
   ```clarity
   (contract-call? .insurance-claims submit-claim u5000000 "Car accident on Highway 101")
   ```

3. **Approve Claim (as adjuster)**
   ```clarity
   (contract-call? .insurance-claims approve-claim u1)
   ```

4. **Settle Claim**
   ```clarity
   (contract-call? .insurance-claims settle-claim u1)
   ```

### Query Examples

```clarity
;; Get claim details
(contract-call? .insurance-claims get-claim-details u1)

;; Check reserves
(contract-call? .insurance-claims get-insurance-reserves)

;; View policyholder history
(contract-call? .insurance-claims get-policyholder-record 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Data Structures

### Claim Record
```clarity
{
  claimant: principal,
  claim-amount: uint,
  incident-description: (string-ascii 256),
  submitted-at: uint,
  deadline: uint,
  claim-status: uint,
  adjuster: (optional principal),
  settlement-date: (optional uint)
}
```

### Policyholder Record
```clarity
{
  total-claims: uint,
  total-payouts: uint,
  latest-claim-id: uint
}
```

## Security Considerations

1. **Access Control**: Only certified adjusters can approve/deny claims
2. **Time Limits**: Claims must be assessed within the assessment period
3. **Reserve Protection**: Claims cannot exceed available reserves
4. **Minimum Amounts**: Claims must meet minimum threshold requirements
5. **Status Validation**: Operations are restricted based on current claim status

## Deployment Notes

1. The deploying address becomes the insurance provider with full administrative privileges
2. The insurance provider is automatically certified as an adjuster
3. Initial reserve balance is zero - funds must be contributed before claims can be settled
4. All monetary values are in microSTX (1 STX = 1,000,000 microSTX)

## Best Practices

1. **Reserve Management**: Maintain adequate reserves to cover potential claims
2. **Adjuster Certification**: Only certify trusted parties as adjusters
3. **Claim Assessment**: Process claims promptly within the assessment period
4. **Documentation**: Use descriptive incident descriptions for audit trails
5. **Monitoring**: Regularly check reserve levels and claim statistics