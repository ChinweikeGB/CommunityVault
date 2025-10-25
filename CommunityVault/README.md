# CommunityVault 🏛️

A democratic resource distribution protocol for Stacks that implements quadratic voting mechanics to ensure fair and community-driven allocation of collective funds.

## Overview

CommunityVault leverages quadratic funding mathematics to create an optimal system for distributing resources to community initiatives. The protocol ensures that initiatives with broad support receive proportionally greater matching from reserve pools, preventing wealth concentration from dominating funding decisions.

### Key Features

- **Quadratic Distribution**: Applies `sqrt(pledger_tally) * base_amount` formula to amplify initiatives with diverse supporter bases
- **Cycle-Based Governance**: Time-boxed distribution cycles with clear start and end blocks
- **Transparent On-Chain Logic**: All pledges and calculations are publicly verifiable
- **Unlimited Initiative Capacity**: Each cycle supports any number of competing initiatives
- **Community Reserve Pools**: Open contribution system for anyone to amplify collective impact
- **Built-in Sybil Resistance**: One pledge per initiative per address

## Core Concepts

### Distribution Cycles
Protocol managers can initiate distribution cycles featuring:
- Customizable labels and descriptions
- Block-based duration configuration
- Independent reserve pools for matching

### Initiatives
Community members register initiatives including:
- Initiative labels and detailed descriptions
- Transparent pledge tracking
- Automatic reserve share calculation

### Pledges
Supporters participate by:
- Committing STX to initiatives they believe in
- Limited to one pledge per initiative per address
- All funds locked until cycle settlement

### Quadratic Mathematics
The distribution formula prioritizes breadth over depth:
- 100 pledgers = 10x reserve multiplier
- 400 pledgers = 20x reserve multiplier
- 10,000 pledgers = 100x reserve multiplier

This ensures initiatives with 100 supporters of 1 STX each receive more matching than initiatives with 1 supporter of 100 STX.

## Contract Functions

### Create Distribution Cycle
```clarity
(create-cycle 
  "Community Projects Q4" 
  "Funding cycle for community-driven initiatives" 
  u1440) ;; ~10 days in blocks
```

### Register Initiative
```clarity
(register-initiative 
  u1 ;; cycle-num
  "Public Library Expansion" 
  "Expand community library with new resources")
```

### Deposit to Reserve
```clarity
(deposit-reserve u1 u1000000000) ;; 1000 STX to matching pool
```

### Commit Pledge
```clarity
(commit-pledge 
  u1 ;; cycle-num
  u1 ;; initiative-num
  u10000000) ;; 10 STX pledge
```

### Settle Cycle
```clarity
(settle-cycle u1) ;; Only cycle manager can execute
```

### Claim Distribution
```clarity
(claim-distribution u1 u1) ;; Initiative originator claims total allocation
```

## Read-Only Functions

- `fetch-distribution-cycle`: Retrieve cycle information
- `fetch-initiative`: Get initiative details
- `fetch-pledge`: Query specific pledge data
- `fetch-cycle-counter`: Get total number of cycles
- `fetch-initiative-count`: Count initiatives in a cycle
- `calculate-reserve-share`: Compute matching allocation for an initiative

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-admin-required` | Action restricted to protocol admin |
| u101 | `err-record-missing` | Cycle or initiative not found |
| u102 | `err-duplicate-record` | Duplicate entry or completed action |
| u103 | `err-invalid-params` | Invalid parameters provided |
| u104 | `err-cycle-inactive` | Cycle not accepting pledges |
| u105 | `err-cycle-complete` | Cycle has expired |
| u106 | `err-pledge-duplicate` | Address already pledged to this initiative |
| u107 | `err-access-denied` | Unauthorized operation |

## Security Model

- **Single Pledge Enforcement**: Prevents sybil attacks through strict one-pledge-per-initiative limits
- **Temporal Boundaries**: Clear launch and expiry blocks prevent manipulation
- **Manager Authorization**: Only cycle managers can settle their cycles
- **Originator Claims**: Only initiative creators can claim distributed funds
- **Immutable Records**: All pledge and distribution data is permanently on-chain


## Use Cases

- **Public Infrastructure**: Roads, parks, community centers
- **Open Source Projects**: Software, documentation, tooling
- **Research Initiatives**: Academic studies, scientific research
- **Arts & Culture**: Museums, galleries, performance spaces
- **Environmental Conservation**: Sustainability projects, green initiatives
- **Education Programs**: Workshops, courses, training materials
- **Healthcare Facilities**: Clinics, wellness programs

## Implementation Notes

### Square Root Calculation
The contract implements an optimized lookup table for square root calculations, supporting values up to 1,000,000. This approach is gas-efficient while maintaining accuracy for typical pledge tallies.

### Reserve Distribution
The current implementation uses a simplified formula (`sqrt(pledgers) * 1_STX`). Production deployments may want to implement more sophisticated allocation algorithms that consider individual pledge amounts.

### Cycle Management
Cycle managers have significant control. Consider implementing multi-sig or DAO governance for production deployments handling large reserves.

## Roadmap

- [ ] Enhanced sybil resistance (identity verification integration)
- [ ] Multi-token support (SIP-010 fungible tokens)
- [ ] Proportional reserve distribution across all initiatives
- [ ] Milestone-based fund releases
- [ ] Governance voting for protocol parameters
- [ ] Initiative categories and filtering
- [ ] Reputation scoring system
- [ ] Mobile-friendly frontend integration

## Technical Specifications

- **Language**: Clarity (Stacks blockchain)
- **Token Standard**: STX (native token)
- **Block Time**: ~10 minutes per block
- **Max Pledgers per Initiative**: 1,000 (configurable via list size)
