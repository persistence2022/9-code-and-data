# Storage requirements for directional rainflow queries

Run this command from the project root containing `analysis` and `extensions`. Use a new or empty output directory. The supplied tables are in [results](results/).

```text
python -B extensions/archive_design/run.py . archive_design_results
```

The calculations used Python 3.12.16 and NumPy 2.3.5 with assertions enabled. Install NumPy with `python -m pip install numpy==2.3.5` if needed. The optional argument `--workers 1` reduces the default four parallel record workers to one. No network connection is needed for the calculations.

## Inputs and computation

The command reads 417 paired histories from `analysis/04_results/formal/records`. Each `raw.bin` holds the normalized pairs in chronological order. The corresponding `query_metrics.csv` supplies direct whole-history costs and directional anchor intervals. The sizes of the four anchor archives come from the files `anchor_W512_K*.bin`. Query angles follow `analysis/04_results/formal/CONFIG_EXECUTED.json`. The two tables `choices.csv` and `file_choices.csv` in `extensions/results/direction_rules` provide the common-grid rule comparisons, dataset labels and reference values for overlapping calculations. Their generation is described in the [extension guide](../README.md).

Each archive represents a complete record. A4, A8, A16 and A32 denote 4, 8, 16 and 32 anchors. Q8 through Q14 use 8 through 14 bits per component. Each block contains at most 512 consecutive pairs. The code serializes every quantizer, decodes the packed codes and counts the projected reconstructed series. It uses the maximum Euclidean error and the sum of the blockwise error variations, including endpoint allowances, to form the cost intervals. The byte count includes a 64-byte file header, a 56-byte header per block and two packed codes per pair. The final partial block is padded to a byte boundary.

For each power, 3 and 5, the selected direction minimizes the nonnegative regret bound computed with the largest competing upper cost. Ties use the first direction in grid order. Direct costs determine realized regret after selection. Each reported bound and realized regret takes the larger value across powers. A record qualifies when the bound is at most 0.01 on each required grid. The joint requirement also limits the maximum relative cost bound over both powers and all 64 prediction directions to 0.05.

The primary grid contains the last 16 angles. The four offset grids take every fourth angle among the first 64 starting at zero-based indices 0, 1, 2 and 3. Selection minimizes file bytes among eligible formats for each history. A tie favors a quantizer and then the listed order. The selected file remains fixed when the grid changes. The direction is chosen anew for each grid. The suffix `_five` means that all five grids enter the eligibility test before the file is selected. In other rows only the primary grid enters the decision requirement. Savings use sums of complete file sizes.

## Tables

| File | Contents |
| --- | --- |
| [matched.csv](results/matched.csv) | Comparison under identical grid requirements. The reference menu uses Q10, Q11 and Q12. The combined menu adds all four anchor formats. Savings are relative to the corresponding quantizer menu. |
| [formats.csv](results/formats.csv), [format_summary.csv](results/format_summary.csv) | File sizes, maximum cost bounds and grid-specific decisions for each format, with totals for the primary, joint and five-grid requirements. |
| [selections.csv](results/selections.csv), [selection_summary.csv](results/selection_summary.csv) | Selected format and corresponding outcomes for each record, followed by counts and sizes by dataset and overall. The `formats` column gives each allowed set. Savings use fixed Q12 as the reference byte count. |
| [aligned_scalar.csv](results/aligned_scalar.csv) | Scalar streams serialized at the 16 primary directions. Each block stores closed costs and ordered residuals. Decoding adds the costs of the concatenated residuals. The table reports bytes, the smaller of these bytes and Q12, the maximum relative discrepancy from direct costs and whether either maximizing direction changed. |
| [mixed.csv](results/mixed.csv), [mixed_summary.csv](results/mixed_summary.csv) | Decisions for A16 on the 64-direction grid. The mixed rule switches both powers from quadratic interpolation to minimum bound when only the latter meets the 1% bound among these two rules. The optimality count allows a relative difference of 1e-12. |
| [finite_joins.csv](results/finite_joins.csv) | Equality of the full range multisets, with a closed cycle represented by two half ranges, before and after reducing the middle sequence. Each ternary middle sequence of length 1 to 7 is paired with all ternary left and right contexts of length 0 to 2. |
| [polygon.csv](results/polygon.csv) | Finite polygonal paths with equal anchor costs. Each row gives the anchor count, power, relative phase, parity case, number of traversals, sample count, maximum anchor discrepancy, realized regret and lower target. |

`certified` counts records whose bounds meet the threshold. `attained` uses realized regret. The columns `all_five_certified` and `all_five_attained` require the same record to meet the threshold on all five grids. Maximum regret and bound columns in the selection summary cover all five grids. Values are fractions except for columns ending in `_pct`. Dataset labels distinguish 342 historical simulations, 72 complete Björkö windows (`external`), two DTU simulations (`external_new_dtu`) and one OpenFAST run (`simulation`).

The aligned scalar comparison uses the primary directions known at encoding. The column `unrotated_byte_difference` subtracts the stored A16 size from the size obtained by serializing the unrotated directions in Python. Near equal projected values, binary64 rounding can change the residual length. The comparisons of file sizes use the measured streams.
