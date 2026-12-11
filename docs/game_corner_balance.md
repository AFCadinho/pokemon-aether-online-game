# Game Corner prototype balance

The default stake is **2 casino tokens**. Players can enter any even stake from **2 to 20**. The Max button selects the highest allowed stake the current balance can cover. The table shows payouts at the default stake. Payouts at other stakes scale in proportion to the amount wagered. The server settles the gross payout. The machine displays the net change after deducting the stake.

| Match | Token payout | Net tokens |
| --- | ---: | ---: |
| Cherry | 4 | +2 |
| Bell | 5 | +3 |
| Star | 6 | +4 |
| Crown | 8 | +6 |
| Aether crystal | 30 | +28 |

The Aether crystal has a fixed **1%** chance on every spin. The four ordinary matches split the remaining win probability equally. The first three spins in a losing streak have win chances of **20%, 25%, and 30%**. After three losses at the same stake, the next spin at that stake is guaranteed to match. A win, closing the machine, or playing a spin at a different stake resets the streak. A spin already started still settles on close.

## Expected play

| Scenario | Result |
| --- | ---: |
| Average spins to the next win from a fresh machine | 2.82 |
| Reach the guarantee before the first win | 42% |
| Long-run payout at one stake with the machine kept open | 114.08% of stakes |
| Payout when the machine is reopened after each spin | 69.63% of stakes |
| Start with 30 tokens and play up to 30 spins at 2 tokens | 37.09 tokens left on average |
| Run out before or on spin 30 from the same starting balance | 0.0033% |

A win ends the cycle. The probabilities of reaching its four spins are 1, 0.80, 0.60, and 0.42. Their sum gives an average cycle of 2.82 spins. The fraction of spins that pay an ordinary win is 1 / 2.82 minus 0.01. The average ordinary payout is 5.75 tokens at the default stake.

The finite-session estimates track the probabilities of each balance and losing streak after each spin. Balances below the stake remain in the final distribution.
