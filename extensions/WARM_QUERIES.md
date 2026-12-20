# Warm directional queries

## Reproduction

Run these commands from `Code_and_Data/extensions` with Python 3.12.16 and NumPy 2.3.5. The second command also uses h5py 3.16.0. Choose fresh output directories and leave assertions enabled. The first command uses the 30 histories from the block-length comparison. The second evaluates the six wind-tunnel histories separately.

```text
python warm_queries.py .. run/warm --quant-check results/quant14.csv
python external_queries.py wind_data run/wind_timing
```

The first analysis reads the 32-anchor streams and the normalized raw paired samples stored in the formal results. It reconstructs the 14-bit payload in memory, then reads back every packed block before querying. The 64-byte header and 56-byte block framing follow the 14-bit comparison. The primary cost and regret bounds and joint outcomes were checked against the supplied anchor queries and the full quantization analysis. Wall times depend on the machine and system load. Repetitions describe timing variability within each record.

## Methods

We timed warm queries on the same 30 complete histories used for the block-length comparison, including one simulation from each of 23 historical groups, four measured windows, one OpenFAST run and both DTU operations. Each request evaluated powers 3 and 5 for the first future direction, the 16 candidates or all 80 directions. We used Python 3.12.16 and NumPy 2.3.5 on Windows 11 with an Intel Core i9-14900KF and a single computational thread. All three methods used the same open-record four-point counter.

Each timed call started from decoded data in memory. With 32 anchors and 512 samples per full block, the anchor method summed closed costs, concatenated and counted the ordered residuals at each anchor, then rebuilt the support polygon and directional intervals. We computed its vertices from successive support lines and checked them against all strips. The 14-bit method joined the decoded blocks, aggregated the error summaries, counted the projected histories and computed the resulting intervals. Direct counting used the normalized raw pairs. Each request recomputed its outputs. Timing excluded encoding, input and output, unpacking, the subsequent decision rule and validation against reference costs. After one warm-up per method and batch size, we ran all six orders of the three methods once per history and batch size. For each history we divided the median anchor time by the median quantized time and summarized these ratios across histories.

## Block-length comparison

| Directions per call | Anchors (ms) | 14-bit (ms) | Raw (ms) | Paired anchor/14-bit ratio, median [Q1, Q3] | Histories with faster anchors |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1.242 | 0.570 | 0.492 | 2.574 [1.790, 7.498] | 0/30 |
| 16 | 1.306 | 8.185 | 8.563 | 0.210 [0.134, 0.630] | 27/30 |
| 80 | 1.306 | 36.585 | 35.976 | 0.0401 [0.0264, 0.1413] | 30/30 |

The time columns give medians across the 30 within-history medians. The ratio column summarizes paired ratios separately. Q1 and Q3 use linear interpolation at the 25th and 75th percentiles.

For a single direction the 14-bit method was faster on every history. Rebuilding the anchor polygon once per batch spread the cost of residual composition over multiple directions. Anchors were faster on 27 of 30 histories for the 16 candidates and on all 30 histories for the full dictionary. For the full dictionary, the joint cost and regret bounds held at both powers in five histories with anchors and in all 30 with quantization. The observed speed advantage for large batches therefore came with less frequent joint certification. Times refer to the in-memory implementations on the specified system.

## Wind-tunnel experiments

The second analysis applies the same three query functions to WT1, WT2 and WT3 in each run. Before timing, the program builds and decodes both archives from the paired tower moments. Each turbine contributes one within-history ratio per batch size. The three turbines in a run share the acquisition period. Each run is summarized separately.

| Run | Directions per call | Anchors (ms) | 14-bit (ms) | Raw (ms) | Paired anchor/14-bit ratio, median [min, max] | Faster anchors |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Steady | 1 | 2.237 | 0.771 | 0.711 | 3.395 [2.900, 4.758] | 0/3 |
| Steady | 16 | 2.388 | 12.002 | 12.002 | 0.236 [0.199, 0.298] | 3/3 |
| Steady | 80 | 2.295 | 57.459 | 57.320 | 0.0463 [0.0399, 0.0607] | 3/3 |
| Unsteady | 1 | 20.204 | 7.705 | 6.712 | 2.622 [2.313, 4.109] | 0/3 |
| Unsteady | 16 | 22.508 | 120.790 | 119.908 | 0.220 [0.162, 0.316] | 3/3 |
| Unsteady | 80 | 21.583 | 492.222 | 483.026 | 0.0417 [0.0343, 0.0628] | 3/3 |

In each run, quantization gave the shorter query time for a single direction on every turbine. Anchors gave the shorter time for both larger batches on every turbine. For the 16-candidate batch, both methods gave zero regret bounds at both powers. For the complete 80-direction batch, anchors also met the 5% cost criterion on one steady and two unsteady histories. Quantization met both criteria on all six histories.

## Timing data

`results/wind_timing/times.csv` gives 324 durations in nanoseconds and method positions. The 18 rows in `paired.csv` give per-history medians in milliseconds and their ratios. The table `summary.csv` gives run-specific medians and ranges across turbines, followed by descriptive summaries across all six records. The file `environment.json` specifies the platform and dependencies.

The 30-history results are in `results/warm`.

- `warm_times.csv` contains all 1,620 elapsed times in nanoseconds and the execution order.
- `warm_paired.csv` gives the 90 history-by-batch medians and ratios.
- `warm_summary.csv` contains aggregate and source-specific summaries.
- `warm_environment.json` records the software versions, clock and method orders.

The file `results/warm/warm_outcomes.csv` gives the raw and anchor numerical differences, joint outcomes, worst cost bounds and worst regret bounds for each of the 30 histories.

## Timing selection from local files

From the extensions directory run `python file_decisions.py .. run/file_decisions` with a fresh destination. The script uses the same 30 complete records as the in-memory comparison. The order of block lengths rotates across records. At each length the two binary files are prepared before timing. One warm-up per format allows the operating system to cache the files. Each format runs first three times and second three times in alternating order.

A call opens and reads one file, decodes it, forms the 16 candidate intervals and returns the index minimizing the regret bound and the corresponding bound at each power. Preparation, reference counts and checks of the returned values occur outside the timed interval. The in-memory protocol ends before selection and uses decoded inputs.

The file `times.csv` contains 1,080 elapsed times in nanoseconds. In `paired.csv`, times are six-call medians in milliseconds. Each ratio uses the two medians on the same history. In `summary.csv`, quartiles use linear interpolation between ordered history ratios. The environment is recorded in `environment.json`.
