# Oracle Manipulation Lab — Threat Model

## 1. Objective

Demonstrate how a lending protocol that relies on a manipulable AMM spot
price can overvalue collateral and permit excessive borrowing.

Build a simplified time-weighted average price (TWAP) oracle and use it
to protect lending operations against temporary spot-price manipulation
and stale price data.

## 2. Assets

- WETH deposited by borrowers as collateral.
- USDC held by the lending contract and made available for borrowing.
- Borrowers' recorded collateral balances.
- Borrowers' outstanding debt.
- The integrity and freshness of the WETH/USDC price used to value collateral.

Both mock tokens use 18 decimals in this lab. This is a simplification;
real USDC uses 6 decimals.

## 3. Trust boundaries and actors

The system contains the following components:

- `SimpleAMM`: a simplified constant-product AMM that holds WETH and
  USDC reserves and exposes a spot price.
- `SimpleTWAPOracle`: accumulates the AMM price over time and caches
  completed TWAP observations.
- `VulnerableLending`: a lending implementation that trusts the AMM
  spot price.
- `SecureLending`: a lending implementation that consults the TWAP oracle.
- Borrowers and traders: users who can deposit collateral, borrow USDC,
  repay debt, withdraw collateral, and trade against the AMM.
- Oracle updaters: any address can call the oracle's `update()` function.

The AMM's reserves and spot price are not trusted as a secure valuation
source for lending decisions.

The oracle is permissionlessly updateable. Its update timing and
observation-window design therefore form part of the trust and threat
model.

## 4. Vulnerability: manipulable spot-price valuation

The AMM spot price is derived from its current reserves.

A sufficiently large trade can move the reserve ratio and temporarily
distort that price.

If a lending protocol uses the manipulated spot price to value collateral,
it can calculate a borrowing limit that is higher than the limit justified
by the underlying market value.

An attacker can therefore attempt to:

1. Trade against the AMM to move its spot price.
2. Deposit collateral whose value is calculated using that manipulated price.
3. Borrow more USDC than the collateral should safely support.

The vulnerable implementation demonstrates the danger of treating an
AMM's instantaneous reserve ratio as a reliable lending oracle.

## 5. Mitigation: time-weighted average price

The TWAP oracle uses the AMM's cumulative price data.

Conceptually, the average price over an observation interval is:

`TWAP = (cumulative price at end - cumulative price at start) / elapsed time`

The cumulative price accounts for how long each price was in effect.
A price that persists for a longer duration contributes more to the
average than a brief price movement.

The implementation:

- Requires at least 10 minutes between observation-window start and update.
- Calculates and caches a completed TWAP in `lastCompletedTwap`.
- Records the completion time in `lastTwapTimestamp`.
- Starts a new observation window after each update.
- Allows anyone to call `update()`.
- Allows consumers to use the last completed TWAP while the next
  observation window accumulates.
- Rejects consultation before the first completed TWAP.
- Rejects a cached TWAP more than one hour old.

The lending protocol uses the cached TWAP rather than the AMM's current
spot price.

## 6. Lending security properties

`SecureLending` applies the following rules:

- Borrowing is limited to 70% of the TWAP-valued collateral.
- Collateral withdrawal must leave enough collateral to cover outstanding
  debt at the 85% liquidation-threshold ratio.
- Borrowing and collateral withdrawal require a usable, fresh oracle price.
- Collateral deposits do not require an oracle consultation.
- Debt repayment does not require an oracle consultation.
- State updates and token transfers use guarded lending operations,
  `SafeERC20`, and `ReentrancyGuard`.

The 85% value is a withdrawal-safety threshold in this simplified lab.
This implementation does not constitute a complete liquidation system.

## 7. Stale-oracle behavior and availability trade-off

When the cached TWAP exceeds its maximum permitted age:

- Borrowing is blocked.
- Collateral withdrawal is blocked because the protocol cannot safely
  evaluate the remaining collateral value.
- Collateral deposits remain available.
- Debt repayments remain available.

This is a fail-closed policy for operations that require price valuation.
It protects valuation-dependent operations at the cost of temporarily
reducing user access to borrowing and collateral withdrawal.

Allowing deposits and repayments without consulting the oracle preserves
two useful operations during an oracle outage or stale-price period.

## 8. Testing assumptions

The lending invariant handler simulates three actors:

- Alice
- Bob
- Charlie

It tracks per-user and aggregate ghost collateral and debt, as well as
aggregate borrowing and repayment.

The handler exercises deposits, borrowing, repayment, and withdrawals.
Ghost accounting is updated only when the corresponding lending operation
succeeds.

The invariant campaign keeps the AMM price and oracle freshness stable.
It therefore tests lending accounting and collateralisation under a
stable price; it does not independently exercise price manipulation or
time-dependent oracle behavior.

Separate deterministic and fuzz tests exercise TWAP calculation,
observation timing, stale-price rejection, and lending behavior when
the oracle becomes stale.

## 9. Limitations

- The AMM and tokens are simplified test implementations, not production
  deployments.
- Both mock tokens use 18 decimals. Decimal normalization for real assets,
  including 6-decimal USDC, is not implemented.
- The oracle uses one cached completed TWAP rather than a ring buffer of
  observations or a rolling multi-window design.
- The minimum observation period is 10 minutes, but there is no maximum
  observation-window duration.
- A permissionless updater can choose when to complete an eligible
  observation window. The minimum period does not prevent an updater
  from waiting longer before updating.
- `MAX_TWAP_AGE` limits the time since the last completed update; it does
  not limit the duration of the observation window itself.
- A sufficiently sustained price distortion can influence a TWAP.
  A TWAP is not inherently manipulation-proof.
- The oracle uses one AMM price source. It does not aggregate independent
  markets or external oracle feeds.
- The implementation does not include a production keeper, heartbeat,
  circuit breaker, or market-liquidity validation system.
- Cumulative-price arithmetic does not implement explicit wraparound
  handling.
- The lending invariant handler does not vary AMM reserves or advance
  time during generated operation sequences.
- The simplified lending contract does not implement a complete
  liquidation mechanism.
- Passing tests do not establish the absence of all vulnerabilities.

## 10. Security properties demonstrated

- Spot-price manipulation can distort collateral valuation in the
  vulnerable lending design.
- The secure lending design uses a cached TWAP instead of the current
  AMM spot price.
- TWAP calculation weights prices by elapsed time.
- The oracle rejects consultation before its first completed observation.
- The oracle rejects stale cached prices.
- Permissionless updates do not immediately make the completed TWAP
  unavailable.
- Borrowing respects the 70% collateral-based limit.
- Withdrawals preserve the 85% collateralisation threshold.
- Stale prices block borrowing and collateral withdrawal.
- Deposits and repayments remain available when the TWAP is stale.
- Lending accounting and collateral backing remain consistent across
  generated handler sequences.
