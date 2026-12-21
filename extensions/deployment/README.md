# Decisions from archived load histories

Run the following command from the directory containing `analysis` and `extensions`. The second argument specifies a new or empty output directory. The calculations use the supplied numerical files. The study used Python 3.12.16 and NumPy 2.3.5. Leave Python assertions enabled.

```text
python -B extensions/deployment/run.py . deployment_results
```

## Input and conventions

* Each of the 417 directories under `analysis/04_results/formal/records` supplies the paired signal in `raw.bin`, direct costs and intervals in `query_metrics.csv`, and serialized anchor streams in `anchor_W512_K*.bin`. Angles follow `QueryAngles` in `analysis/04_results/formal/CONFIG_EXECUTED.json`. Costs refer to the normalized coordinates of each record. All direction indices start at one.
* The [archive analysis](../archive_design/README.md) supplies `results/formats.csv`, the individual file sizes and bounds used for whole-record selection. Its `archives.py` supplies the block quantizer, binary layouts and four-point reduction. Open records count residual ranges at half weight. The [direction analysis](../README.md) supplies `results/direction_rules/choices.csv` for the common grid.
* The 80 angles comprise 64 prediction directions followed by 16 primary candidates. Each of four additional grids takes every fourth prediction direction, starting at indices 1 to 4 for `offset0` to `offset3`. The five grids are evaluated separately at each power, 3 and 5. A tie in direction selection takes the first candidate. Errors, regret and bounds are fractions. The 1% criterion applies to regret and the 5% criterion to relative cost error.

## Complete histories

[Directions](results/directions.csv) and [rule summaries](results/direction_summary.csv) compare choices among the 64 prediction directions with 32 anchors. The nearest rule recomposes each anchor by adding its closed costs and the four-point cost of its ordered residuals. It selects the nearest candidate to the first anchor attaining the largest root at the given power. The other four choices come from the direction analysis. The columns `i3` and `i5` identify the selected directions. The bound excludes the selected direction from its rival set. Each record contributes the larger bound and the larger regret across the two powers. The optimality count allows a relative shortfall of at most 1e-12.

[Storage](results/storage.csv) reports the smallest file meeting the 1% regret bound on all five grids. The `quant` menu offers Q10, Q11 and Q12. The `mixed` menu adds A4, A8, A16 and A32. Q denotes bits per component and A denotes the number of anchors. Selection breaks equal byte counts in favor of quantization, then uses the listed order. The column `bound64` gives the maximum cost error bound over the 64 prediction directions and both powers. For `joint_fmt` and `joint_bytes`, selection additionally requires this bound to be at most 5% and expands the quantizer range to Q8 through Q14 in both menus.

[Grid choices](results/choices.csv) and [storage summaries](results/storage_summary.csv) use the first selection for each menu. The program retrieves the selected anchor intervals or reconstructs the quantized waveform from packed blocks and counts it again. For each power and grid, the selected direction minimizes the regret bound. The columns `lower` and `upper` are its cost limits. The relative error of their harmonic mean is `cost_error`, with guarantee `cost_bound`. The largest upper limit over the grid, `grid_upper`, and `lower` enclose both `selected_cost` and `peak_cost`. The harmonic mean of `lower` and `grid_upper`, `dual_estimate`, has relative error bound `dual_bound` for either target. The larger observed relative error is `dual_actual`. These cost comparisons leave the original direction choices and file sizes unchanged. In the summary, `winner_pass` counts individual choices meeting both the regret and selected-cost requirements. The `pass64` count uses complete records.

## Appending an exact suffix

[Prefix choices](results/prefixes.csv) and [prefix summaries](results/prefix_summary.csv) use the same 72 complete Björkö windows at three target fractions. For a record of N pairs and fraction f, the prefix contains 512 × max(1, floor(fN/512)) pairs. The actual split can coincide across fractions on short records. Each prefix uses the record's coordinate system. Only the prefix enters the five-grid eligibility bounds and the byte comparison. Bytes include the header and complete serialized prefix blocks. Each menu uses the same uncompressed suffix, excluded from these byte counts.

The selected file stays fixed. For anchors, each direction receives the corresponding suffix projection after the prefix residuals. Closed prefix costs enter once. Adjacent support lines in scaled root coordinates give the polygon vertices. The computation expands the root interval by 256 floating-point spacings at the larger of unity and the maximum normalized upper root. For quantization, the decoded prefix precedes the exact suffix. The prefix variation allowance already includes the endpoint term at this join.

After both selections, direct prefix counts measure the initial regret. The rule chooses directions again on the extended record. Each bound or error column takes its own maximum over the five grids and two powers. The fields `worst_grid` and `worst_power` identify the first combination with maximum realized regret after the join. The fields `post_cost_bound` and `post_cost_error` concern the selected directions. The summary distinguishes prefixes passing the original test, continuations certified by the new bounds and continuations meeting the target by direct count.

## Separating bit depth and cost requirements

[Depth comparisons](results/depths.csv) hold the five decisions fixed as requirements and vary the available bit depths with and without the 64 cost tests. The paired count is the number of records admitting a file under both menus. With `require_all64` equal to one, each power must also meet the 5% cost test at all 64 prediction directions. Byte totals use only those paired records. `saving_pct` is in percent. The minimum files for selection alone also meet the selected-cost criterion. For the common estimate of selected cost and grid peak, the relative error bound equals the larger of the selected-cost bound and `regret_bound / (2 - regret_bound)`.
