# TerraNova - Virtual World Economics & Land Registry Engine

## Overview

TerraNova is a Clarity smart contract powering a decentralized virtual world economy on the Stacks blockchain. It provides a complete land registry system where landowners register parcels with resource metadata, prospectors bid on extraction rights, and royalties flow automatically.

## Design Philosophy

The contract treats virtual land as a **productive asset** — not just a collectible. Each parcel contains resource maps and terrain data that inform extraction value. The auction system ensures market-driven pricing for extraction rights.

### Participants

- **Land Owners**: Register parcels with resource and terrain metadata
- **Prospectors**: Bid on extraction rights during auction windows
- **World Authority**: Governs royalty rates and economic parameters

### Parcel Lifecycle

1. Owner registers a parcel with `register-parcel`, setting a reserve price and auction duration
2. Prospectors place bids via `place-bid` during the auction window
3. Owner can `close-auction` early to accept the leading bid
4. Owner can `delist-parcel` if no bids have been placed

## Functions

### Read-Only

| Function | Description |
|----------|-------------|
| `get-parcel` | Retrieve parcel details |
| `get-prospector-bid` | Look up a prospector's bid |
| `parcel-claimed` | Check if parcel ID is registered |
| `is-auction-live` | Check if auction is active |
| `is-extraction-granted` | Check if auction deadline passed |
| `compute-royalty` | Calculate royalty for a sale value |

### Public

| Function | Description |
|----------|-------------|
| `register-parcel` | Register a new land parcel |
| `place-bid` | Bid on a parcel's extraction rights |
| `close-auction` | End auction early (owner only) |
| `delist-parcel` | Remove unbid parcel (owner only) |
| `modify-royalty-rate` | Update royalty rate (authority only) |

## Error Codes

| Code | Meaning |
|------|---------|
| u800 | Access denied |
| u802 | Parcel unregistered |
| u803 | Extraction complete |
| u805 | Bid insufficient |
| u807 | Not the land owner |
| u811 | Authority-restricted action |
| u813-u815 | Blank required fields |

## Deploy

```bash
clarinet contract-deploy contracts/terra-nova.clar
```

### Summary
Adds TerraNova, a virtual world economics contract built in Clarity for the Stacks blockchain. The contract creates a decentralized land registry where virtual parcels are registered with resource metadata and auctioned to prospectors for extraction rights.

### Changes
- Added `contracts/terra-nova.clar` implementing the full land parcel lifecycle
- Built prospector bidding system with reserve price and leading bid tracking
- Implemented owner-controlled auction closure and parcel delisting
- Added royalty rate governance managed by the world authority
- Comprehensive input validation for parcel names, resource maps, and terrain data

### Architecture Notes
- Each parcel stores resource-map and terrain-data as on-chain metadata
- Bids are tracked per-prospector per-parcel for transparency
- Auction windows are block-height based for deterministic timing

### Testing Summary
- Parcel registration, bidding, and auction closure tested
- Authorization checks validated for owner-only operations
- Royalty calculations verified at boundary values
