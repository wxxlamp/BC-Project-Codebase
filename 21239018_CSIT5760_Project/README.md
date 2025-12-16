## Flow Guide

### 1. Get Token
**Function:** `buyToken`
- Passengers can purchase tokens directly through this function

### 2. Redeem Token
**Prerequisites:**
- Passenger must have sufficient token balance
- Obtain tokens via `buyToken` or `mintToken`

**Process:**
- Minter verifies access tier using `hasTierAccess`
- Upon verification, minter calls `burnToken` to redeem

### 3. Update Token Price
**Function:** `updateTokenPrice`
- Admin-only operation
- Allows modification of token pricing

### 4. Transfer Token
**Function:** `transfer`
- Passengers can transfer tokens between accounts
