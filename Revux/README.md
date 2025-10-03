# Revux Smart Contract

A Clarity smart contract for managing token velocity coefficients with steward-based access control on the Stacks blockchain.

## Overview

Revux is designed to calculate and manage token velocity metrics through configurable coefficients. The contract implements a stewardship model where designated stewards can adjust velocity parameters while the protocol founder maintains ultimate control.

## Key Features

- **Dynamic Coefficient Management**: Adjust velocity coefficients within defined bounds
- **Steward-Based Governance**: Multi-tiered permission system with founder and steward roles
- **Historical Tracking**: Timeline of coefficient changes linked to block heights
- **Trader-Specific Coefficients**: Custom velocity calculations per trader
- **Safety Controls**: Maximum bounds and live/pause functionality

## Architecture

### Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `max-coefficient` | 10000 | Maximum allowed coefficient (100.00%) |
| `err-founder-only` | u100 | Error: Founder-only operation |
| `err-invalid-coefficient` | u101 | Error: Coefficient out of bounds |
| `err-coefficient-not-found` | u102 | Error: Coefficient not found |
| `err-permission-denied` | u103 | Error: Insufficient permissions |

### Data Variables

- **primary-coefficient** (uint): Global velocity coefficient (default: 500 = 5.00%)
- **last-recorded-block** (uint): Most recent block height of coefficient change
- **coefficient-delta** (uint): Increment/decrement step size (default: 100 = 1.00%)
- **is-live** (bool): Contract operational status (default: true)

### Data Maps

1. **designated-stewards**: Tracks authorized steward principals
2. **coefficient-timeline**: Historical record of coefficient changes with block height and timestamp
3. **trader-coefficients**: Trader-specific coefficient overrides

## Core Functions

### Administrative Functions

#### `launch()`
Initializes the contract and records the starting coefficient in the timeline.

```clarity
(contract-call? .token-velocity launch)
```

#### `add-steward(steward: principal)`
**Founder only.** Grants steward privileges to a principal.

```clarity
(contract-call? .token-velocity add-steward 'SP...)
```

#### `remove-steward(steward: principal)`
**Founder only.** Revokes steward privileges.

```clarity
(contract-call? .token-velocity remove-steward 'SP...)
```

#### `toggle-live()`
**Founder only.** Toggles contract between active and paused states.

```clarity
(contract-call? .token-velocity toggle-live)
```

### Coefficient Management

#### `set-primary-coefficient(new-coefficient: uint)`
**Steward only.** Sets the global velocity coefficient. Must be ≤ 10000 and contract must be live.

```clarity
(contract-call? .token-velocity set-primary-coefficient u750)
```

#### `adjust-coefficient(amplify: bool)`
**Steward only.** Increases or decreases the coefficient by the current delta value.

```clarity
;; Increase coefficient
(contract-call? .token-velocity adjust-coefficient true)

;; Decrease coefficient
(contract-call? .token-velocity adjust-coefficient false)
```

#### `set-delta(delta: uint)`
**Steward only.** Sets the step size for coefficient adjustments. Maximum delta is 1000 (10%).

```clarity
(contract-call? .token-velocity set-delta u50)
```

#### `set-trader-coefficient(trader: principal, coefficient: uint)`
**Steward only.** Sets a custom coefficient for a specific trader.

```clarity
(contract-call? .token-velocity set-trader-coefficient 'SP... u1000)
```

### Velocity Calculations

#### `calculate-velocity(token-volume: uint, rounds: uint)`
Calculates velocity using the primary coefficient.

```clarity
(contract-call? .token-velocity calculate-velocity u100000 u5)
;; Returns velocity based on: (volume * coefficient * rounds) / 10000
```

#### `calculate-trader-velocity(trader: principal, token-volume: uint, rounds: uint)`
Calculates velocity using trader-specific coefficient if set, otherwise uses primary coefficient.

```clarity
(contract-call? .token-velocity calculate-trader-velocity 'SP... u100000 u5)
```

### Read-Only Functions

#### `get-primary-coefficient()`
Returns the current global coefficient.

#### `get-trader-coefficient(trader: principal)`
Returns trader-specific coefficient or primary coefficient if none is set.

#### `get-coefficient-timeline(target-block: uint)`
Retrieves historical coefficient data for a specific block height.

#### `get-last-recorded()`
Returns the block height of the last coefficient change.

#### `is-steward(user: principal)`
Checks if a principal has steward privileges.

#### `is-protocol-live()`
Returns the contract's operational status.

#### `get-delta()`
Returns the current coefficient adjustment delta.

#### `get-protocol-founder()`
Returns the founder's principal address.

#### `get-coefficient-percentage()`
Returns the coefficient as a percentage (coefficient / 100).

#### `get-effective-coefficient(trader: principal)`
Returns the effective coefficient for a trader (custom or primary).

## Coefficient System

### Basis Points Representation

Coefficients are stored as basis points where 10000 = 100%:
- 500 = 5.00%
- 1000 = 10.00%
- 100 = 1.00%

### Velocity Formula

```
velocity = (token-volume * coefficient * rounds) / 10000
```

**Example:**
- Volume: 100,000 tokens
- Coefficient: 500 (5%)
- Rounds: 5
- Velocity: (100,000 * 500 * 5) / 10,000 = 25,000

## Permission Model

### Founder (Protocol Creator)
- Add/remove stewards
- Toggle contract live status
- All steward permissions

### Stewards
- Set primary coefficient
- Adjust coefficient by delta
- Set trader-specific coefficients
- Modify delta value

### Public
- Calculate velocities (read-only access to calculations)

## Security Features

1. **Bounded Coefficients**: Maximum coefficient of 10,000 (100%) prevents extreme values
2. **Delta Limits**: Maximum delta of 1,000 (10%) prevents large jumps
3. **Live Status Check**: Coefficient modifications require contract to be live
4. **Permission Checks**: All sensitive functions verify caller authorization
5. **Historical Audit Trail**: All coefficient changes are recorded with block heights

## Usage Example

```clarity
;; 1. Launch the contract
(contract-call? .token-velocity launch)

;; 2. Add a steward
(contract-call? .token-velocity add-steward 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; 3. Set primary coefficient to 7.5%
(contract-call? .token-velocity set-primary-coefficient u750)

;; 4. Calculate velocity for 50,000 tokens over 3 rounds
(contract-call? .token-velocity calculate-velocity u50000 u3)
;; Returns: 11,250

;; 5. Adjust coefficient upward by delta (1%)
(contract-call? .token-velocity adjust-coefficient true)
;; New coefficient: 850 (8.5%)

;; 6. Set trader-specific coefficient
(contract-call? .token-velocity set-trader-coefficient 
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
    u1200)

;; 7. Calculate trader-specific velocity
(contract-call? .token-velocity calculate-trader-velocity 
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
    u50000 
    u3)
;; Returns: 18,000 (using 12% coefficient)
```

## Development & Testing

### Prerequisites
- Clarinet CLI for testing and deployment
- Stacks blockchain node access

### Testing Checklist
- [ ] Founder-only functions reject non-founder calls
- [ ] Steward functions work for both founder and stewards
- [ ] Coefficient bounds are enforced (≤ 10,000)
- [ ] Delta bounds are enforced (≤ 1,000)
- [ ] Live status prevents modifications when paused
- [ ] Timeline correctly records coefficient changes
- [ ] Velocity calculations are accurate
- [ ] Trader-specific coefficients override correctly

## Best Practices

1. **Initialize First**: Always call `launch()` before using the contract
2. **Gradual Changes**: Use `adjust-coefficient()` for incremental changes rather than large jumps
3. **Monitor Timeline**: Track coefficient changes via `get-coefficient-timeline()`
4. **Steward Management**: Regularly audit steward list and remove inactive stewards
5. **Emergency Pause**: Use `toggle-live()` to pause the contract if issues are detected