# Game Corner prototype balance

The default stake is **2 casino tokens**. Players can enter any even stake from **2 to 20**. The Max button selects the highest allowed stake the current balance can cover. The table shows payouts at the default stake. Payouts at other stakes scale in proportion to the amount wagered. The server settles the gross payout. The machine displays the net change after deducting the stake.

| Match | Token payout | Net tokens |
| --- | ---: | ---: |
| Cherry | 4 | +2 |
| Bell | 5 | +3 |
| Star | 6 | +4 |
| Crown | 8 | +6 |
| Aether crystal | 30 | +28 |

The Aether crystal has a fixed **1%** chance on every spin. The four ordinary matches split the remaining win probability equally. Total win chance starts at **20%** and increases by **5 percentage points** after each loss up to **40%**. Any win or closing the machine resets the next spin to 20%. The first spin at a different stake also starts at 20%. A spin already started still settles on close.

## Expected play

| Scenario | Result |
| --- | ---: |
| Average spins to the next win from a fresh machine | 3.50 |
| Reach the maximum bonus before the first win | 27.3% |
| Eight consecutive losses from a fresh machine | 3.54% |
| Long-run payout with the machine kept open | 94.21% of stakes |
| Payout when the machine is reopened after each spin | 69.63% of stakes |
| Start with 30 tokens and play up to 30 spins | 25.70 tokens left on average |
| Run out before or on spin 30 from the same starting balance | 8.94% |

For the long-run estimate, a cycle starts at 20% and ends with the next win. The probabilities of reaching its first five spins are 1, 0.80, 0.60, 0.42, and 0.273. Once the chance reaches 40%, the remaining duration at that level averages 1 / 0.40 spins. This gives a cycle length of 3.5025 spins. The fraction of spins that pay an ordinary win is 1 / 3.5025 minus 0.01. The average ordinary payout is 5.75 tokens.

The finite-session estimate propagates the probability of each balance and bonus combination after each spin, preserving states that can no longer cover the stake. A seeded simulation of 200,000 sessions returned 25.72 tokens on average, with 8.96% running out by spin 30.

Keep these values for the first wallet integration. The 94.21% figure describes play across many spins with the bonus retained. Short sessions begin at the 20% base chance and have a lower expected payout.
