# Archive choice for paired tower bending and wind tunnel records

From the unpacked project root containing `analysis`, `extensions` and `SOURCE_DATA_MAP.csv`, run the following command. Use a new output directory and keep Python assertions enabled.

```text
python -B extensions/physical_comparison/compare.py . physical_results
```

Python 3.12.16, NumPy 2.3.5 and h5py 3.16.0 were used. The optional argument `--workers 1` runs the record calculations on one process instead of the default four. The [archive routines](../archive_design/archives.py) serialize the files, and the [wind tunnel routines](../external_validation/external_check.py) provide channel screening and four-point reference counts.

## Inputs and comparisons

For the 342 historical simulations, the paired signals are the orthogonal tower bending moments Mx and My at 87.5 m in columns 50 and 51, counting from one. The record and group identifiers match those in `SOURCE_DATA_MAP.csv`. Only the signal pair changes relative to the historical bending and torque comparison. The [wind tunnel inputs](../wind_data/README.md) supply tower signals NS and EW for each of three turbines in each of two synchronized runs. The [screening procedure](../external_validation/README.md) retains all 150,000 samples per turbine under unsteady inflow and 14,999 samples per turbine after trimming the first row under steady inflow. The wind tunnel comparisons use the same six records as the timing analysis. Turbines within a run share the inflow experiment.

The program subtracts the first pair and divides both components by the maximum of one and the two absolute initial components. It counts every direction on the complete paired history before evaluating the decoded archives. Direct costs supply the reference for observed errors only. All decisions use intervals. Each archive stores blocks of at most 512 new pairs. Reported byte counts include the complete serialized headers, packed levels or ordered residuals and the final partial block.

A4, A8, A16 and A32 use uniformly spaced anchors. Q8 through Q14 denote scalar quantization with 8 through 14 bits per component. The primary grid takes the last 16 angles in `analysis/04_results/formal/CONFIG_EXECUTED.json`. Each offset grid takes every fourth angle among the first 64 starting at index 0, 1, 2 or 3. Each grid has 16 candidates. Powers 3 and 5 have separate choices. The first minimizer of the interval regret bound wins each comparison. The program retains the smallest eligible file per record and favors quantization in a tie.

| Service | Quantizer menu | Required bounds |
| --- | --- | --- |
| `direction` | Q10–12 | Regret at most 1% on all five grids at both powers |
| `winner` | Q10–12 | Direction criterion plus a relative cost error bound of 5% at every chosen direction |
| `direction_extended` | Q8–14 | Same as `direction` |
| `winner_extended` | Q8–14 | Same as `winner` |
| `all64` | Q8–14 | Direction criterion plus a relative cost error bound of 5% across the first 64 directions at both powers |

The `combined` menu adds the four anchor formats to the quantizers for each service. The `all64` criterion evaluates costs on the 64 prediction directions, while the `winner` criterion includes the selected directions on the primary grid.

## Output tables

The [results](results/) use fractions except for `saving_pct`. All cost errors use the estimate given by the harmonic mean of the two interval endpoints.

- [formats.csv](results/formats.csv) gives all 11 formats for each of the 348 histories. Grid-specific suffixes `m3` and `m5` are one-based indices within each grid. Grid-specific bounds, realized regrets and selected cost metrics take the larger value over the two powers. The fields `bound`, `regret`, `selected_bound` and `selected_error` take the largest value over the five grids and both powers. The `all64` fields take the largest value over both powers and 64 directions.
- [choices.csv](results/choices.csv) gives each chosen file and its metrics. Empty format and metric cells indicate no eligible file in that menu.
- [summary.csv](results/summary.csv) counts eligible records and sums the corresponding byte totals in `quantized_total` and `combined_total`. The paired columns `quantized_bytes`, `combined_bytes`, `saving_pct` and `smaller` use only the `matched` histories with a feasible file in both menus. Savings divide the paired byte difference by the paired quantized bytes. The steady and unsteady rows partition the tunnel rows.

The code compares A32 and Q14 sizes, primary regret bounds and 64-direction cost bounds with the corresponding values in [xy_blocks.csv](../results/xy_blocks.csv) and [summary.csv](../external_validation/summary.csv). It checks direct costs against all format intervals and compares decoded anchor costs with whole-history counts. The anchor calculations use the scale normalization and outward adjustment for root bounds described in the manuscript.
