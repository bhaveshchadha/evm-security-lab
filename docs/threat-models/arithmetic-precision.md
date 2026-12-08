# Arithmetic and Precision Threat Model

## 1. Overview

This lab examines arithmetic vulnerabilities in Solidity smart contracts, with particular emphasis on share-based vault accounting.

Smart contracts frequently perform financial calculations involving multiplication, division, rounding, and asset-to-share conversions. Small arithmetic errors can produce economically significant outcomes.

The main risks examined in this lab are:

1. Integer division and precision loss.
2. Intermediate multiplication overflow.
3. Incorrect rounding direction.
4. Share-price manipulation through direct donations.
5. Inflation attacks against initial or low-liquidity vaults.
6. Deposits that mint zero shares.
7. Incorrect asset and share accounting.

The lab implements both intentionally vulnerable and protected share vaults, then evaluates their behaviour using deterministic tests, fuzz tests, invariant tests, and mutation testing.

## 2. Assets and Security Objectives

### Assets being protected

The primary assets are:

- ETH deposited by vault users.
- Shares representing claims on vault assets.
- The relationship between total vault assets and total outstanding shares.

### Security objectives

The vault should maintain the following properties:

1. Users must not receive fewer or more shares than the defined conversion rules permit.
2. Users must not withdraw more assets than their shares entitle them to.
3. Share accounting must remain consistent across deposits, mints, withdrawals, and redemptions.
4. Rounding must not systematically favour the operation being executed at the expense of other vault participants.
5. Donations must not make the share accounting vulnerable to an exploitable inflation attack.
6. Deposits that would mint zero shares must revert rather than silently accepting assets.
7. ETH entering and leaving the vault must be accounted for correctly.

## 3. Integer Arithmetic and Precision Loss

Solidity integer division truncates fractional results.

For example:

    uint256 result = 10 / 3;

The result is 3, not 3.333...

This behaviour is important in financial contracts because a division that discards a fractional amount can transfer value between users or create accounting discrepancies.

A common share conversion is:

    shares = assets * totalShares / totalAssets;

The result is an integer. Any fractional share is discarded when using ordinary integer division.

The security implications depend on:

- The direction of the rounding.
- The order of multiplication and division.
- The size of the numerator and denominator.
- The economic operation being performed.
- The number of times the operation can be repeated.

Rounding is therefore an economic security decision, not merely an implementation detail.

## 4. Multiplication Overflow

Consider:

    uint256 result = (a * b) / denominator;

Even if the final quotient fits within uint256, the intermediate multiplication `a * b` may exceed the maximum representable uint256 value.

Solidity 0.8 and later revert on arithmetic overflow by default. This prevents silent wrapping, but it does not make the calculation safe: the operation can still revert even when the mathematically correct final answer would fit.

### Mitigation: Math.mulDiv

The secure vault uses OpenZeppelin's `Math.mulDiv`.

It calculates a multiplication followed by division using a 512-bit intermediate product, allowing calculations that would overflow a normal uint256 multiplication.

The implementation also supports explicit rounding modes.

Important limitation:

`Math.mulDiv` protects the multiplication-and-division calculation. It does not automatically protect separate additions or state updates.

For example:

    totalShares + VIRTUAL_SHARES

and:

    address(this).balance + VIRTUAL_ASSETS

are still ordinary checked Solidity additions and can revert if they overflow.

## 5. Rounding Direction

The secure vault uses explicit rounding rules based on the economic operation.

| Operation | Conversion | Rounding |
|---|---|---|
| deposit | Assets to shares | Floor |
| mint | Shares to required assets | Ceil |
| withdraw | Assets to shares burned | Ceil |
| redeem | Shares to assets received | Floor |

### Deposit: round shares down

A deposit converts assets into shares.

The vault should not issue more shares than the deposited assets justify.

Rounding down prevents a depositor from receiving an excessive share entitlement due to fractional calculations.

### Mint: round required assets up

A mint requests an exact number of shares.

The vault calculates how many assets are required to issue those shares.

Rounding up ensures that the user pays enough assets for the requested shares.

### Withdraw: round shares burned up

A withdrawal requests an exact amount of assets.

The vault calculates how many shares must be burned.

Rounding up ensures the user surrenders enough shares to cover the requested assets.

### Redeem: round assets down

A redemption requests an exact number of shares to surrender.

The vault calculates the assets returned.

Rounding down prevents the vault from paying more assets than the share conversion justifies.

## 6. Donation and Inflation Attack

### Vulnerable implementation

`VulnerableShareVault` calculates shares using:

    mintedShares = (msg.value * totalShares) / assetsBeforeDeposit;

The vault also accepts direct ETH transfers through its receive function.

An attacker can manipulate the relationship between assets and shares by donating ETH directly to the vault.

### Example attack

Assume the vault starts empty.

1. The attacker deposits 1 wei and receives 1 share.
2. The attacker directly donates 1 ETH to the vault.
3. A victim deposits 1 ETH.
4. The victim's share calculation becomes:

       1 ETH * 1 share / (1 ETH + 1 wei)

5. Integer division truncates the result to zero shares.
6. The victim receives no shares despite depositing ETH.
7. The attacker redeems the attacker's share and captures the victim's deposit.

The important vulnerability is that the attacker manipulates the exchange rate before the victim deposits.

A depositor who receives zero shares has effectively transferred assets into the vault without receiving a corresponding share claim.

### Security impact

Depending on the vault's design and accounting, the attacker may capture a victim's deposit or cause other users to suffer substantial losses.

The vulnerable implementation demonstrates why share calculations must account for donation-driven exchange-rate manipulation.

## 7. Virtual Shares and Virtual Assets

`SecureShareVault` introduces virtual offsets:

    uint256 private constant VIRTUAL_SHARES = 1;
    uint256 private constant VIRTUAL_ASSETS = 1;

These values are included in the share conversion calculations.

For example, the deposit calculation becomes:

    shares = assets * (totalShares + VIRTUAL_SHARES)
             / (assetsBeforeDeposit + VIRTUAL_ASSETS);

The virtual offsets establish a non-zero virtual exchange-rate base.

They make donation-based inflation attacks less profitable by changing the relationship between donated assets and the attacker's share ownership.

### Important limitation

Virtual offsets do not guarantee that every deposit receives a positive number of shares.

A sufficiently large donation can still make a small deposit calculate to zero shares.

The secure vault therefore explicitly checks:

    require(mintedShares > 0, "Deposit too small");

If the calculation produces zero shares, the deposit reverts. The transaction does not silently accept the user's ETH.

Virtual offsets mitigate the inflation attack; the zero-share check prevents deposits that cannot receive a positive share allocation.

## 8. Share Vault Operations

The secure vault supports four operations.

### deposit( )

The user supplies ETH and receives the number of shares calculated by the vault.

- Uses `Math.mulDiv`.
- Rounds shares down.
- Rejects zero-value deposits.
- Rejects deposits that would mint zero shares.

### mint(sharesToMint)

The user requests an exact number of shares and supplies the required ETH.

- Calculates required assets using `Math.mulDiv`.
- Rounds required assets up.
- Requires the supplied ETH to equal the calculated amount.

### withdraw(assetsToWithdraw)

The user requests an exact amount of ETH.

- Calculates the shares that must be burned.
- Rounds shares up.
- Checks the user's share balance.
- Updates accounting before transferring ETH.

### redeem(sharesToRedeem)

The user surrenders an exact number of shares and receives the corresponding ETH.

- Calculates assets using `Math.mulDiv`.
- Rounds assets down.
- Checks share ownership.
- Updates accounting before transferring ETH.

The withdrawal and redemption functions also use checks-effects-interactions ordering to update accounting before the external ETH transfer.

## 9. Testing and Verification Strategy

The lab uses several testing approaches.

### Deterministic tests

These demonstrate known arithmetic and economic scenarios, including:

- The vulnerable donation/inflation attack.
- The effect of virtual offsets.
- Correct floor and ceiling behaviour.
- `Math.mulDiv` when an intermediate multiplication would overflow.
- Exact mint and withdrawal calculations.
- Rejection of withdrawals exceeding a user's shares.

### Fuzz tests

Fuzz tests explore many input combinations to verify:

- Donation resistance and zero-share handling.
- Deposit rounding down.
- Mint asset requirements rounding up.
- Withdrawal share requirements rounding up.
- Redemption asset calculations rounding down.

### Invariant tests

The share vault handler performs deposits, donations, mints, withdrawals, and redemptions across multiple actors.

Ghost accounting independently tracks actor shares, total shares, assets entering the vault, and assets leaving it.

The invariants verify:

1. Contract total shares equal ghost total shares.
2. Individual actor shares equal ghost accounting.
3. The sum of actor shares equals ghost total shares.
4. Assets entering the vault equal assets remaining plus assets paid out.

### Mutation testing

Two deliberate mutations were tested:

1. Changing deposit rounding from Floor to Ceil.
2. Changing withdrawal rounding from Ceil to Floor.

The corresponding fuzz tests detected both mutations.

After each experiment, the production contract was restored and the original test passed again.

## 10. Residual Risks and Scope Limitations

This is an educational share vault, not a production-ready ERC-4626 implementation.

The following limitations remain relevant:

- Virtual offsets reduce donation-based inflation attacks but do not guarantee positive shares for every deposit.
- The zero-share check protects depositors from deposits that would mint no shares, but it does not eliminate every possible economic risk.
- `Math.mulDiv` does not protect independent additions or state updates from overflow.
- The implementation does not provide the full ERC-4626 interface or all of its behavioural requirements.
- It does not implement fees, pausing, access control, or emergency withdrawal mechanisms.
- The handler's operation preconditions use the same conversion formulas as the vault. Ghost accounting independently checks recorded shares and ETH flows, but it is not a fully independent economic pricing oracle.
- Passing the included tests does not establish that the implementation is free of all vulnerabilities.

A production implementation would require additional review of extreme values, rounding economics, donation behaviour, integration assumptions, and ERC-4626 compliance.

## 11. Conclusion

Arithmetic vulnerabilities can arise even when Solidity prevents ordinary integer overflow.

Integer division, rounding direction, intermediate multiplication, and share-price manipulation can all affect the economic security of a vault.

This lab demonstrates several important defensive techniques:

- Use `Math.mulDiv` for multiplication-and-division calculations that may overflow an intermediate uint256 product.
- Select rounding directions according to the economic operation.
- Account for donation-driven share-price manipulation.
- Use virtual offsets to mitigate inflation attacks.
- Reject deposits that would mint zero shares.
- Verify accounting through deterministic tests, fuzzing, invariants, and mutation testing.

Arithmetic correctness must be evaluated in terms of both code behaviour and economic consequences.
