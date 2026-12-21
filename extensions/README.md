# Rainflow costs and direction selection after joining archived load histories

## Reproducing the additional analyses

[Repository](https://github.com/persistence2022/9-code-and-data.git)

Use a repository checkout with all Git LFS objects downloaded or extract all five ZIP files into one directory. Change to `extensions` before running the commands below. The argument `..` points to the project root. The supplied tables are in `results`. Use a new output directory in place of `run` for each complete analysis. Leave Python assertions enabled.

The calculations used Python 3.12.16 and NumPy 2.3.5. The external wind tunnel analysis additionally used h5py 3.16.0. Python 3.11 or newer is needed for its file digest check. To reproduce the test environment, install the matching dependencies in a separate Python environment.

```text
python -m pip install numpy==2.3.5 h5py==3.16.0
```

## Paired histories and directional bounds

Run the first command before the commands with `--csv` so that the output directory exists.

```text
python study_summaries.py .. run
python decision_analysis.py .. run
python check_candidates.py .. --out run
python check_anchor_dictionaries.py .. --csv run/sensitivity.csv
python check_observed_regret.py .. --csv run/observed.csv
python extrema.py .. run
```

| Result in `results` | Interpretation |
| --- | --- |
| `anchor_summary.csv` | Counts and median size and time ratios for the existing MATLAB analysis. The 128- and 2,048-sample block comparisons use the same 30 histories. The 512-sample comparison uses all 417 eligible histories. |
| `windows.csv` | Source timestamps, gap scores, segment counts and primary eligibility for all 95 Björkö windows. For N samples, `repeat_share` divides the number of equal adjacent pairs by N − 1. The sampling figure in Supplementary Fig. S1(d) divides the same count by N. Multiply the CSV value by (N − 1)/N for that convention. |
| `decision_analysis.csv` | Independent choices at powers 3 and 5, and the criterion obtained by requiring a single candidate at both powers. The reference for `shortfall_vs80` is the largest cost among the 80 queried directions. Candidate indices here start at one. |
| `candidate_summary.csv`, `candidate_details.csv` | The original 16 candidates, the common 64 directions, four subsets of 16 drawn at stride four, and the gain 1 + 0.01 cos(2θ). The script also checks a circular path and prints the geometric bound. The summary uses percentages for columns ending in `_pct`. The detail table uses fractions and zero-based indices. |
| `sensitivity.csv` | Bounds reconstructed from 417 stored 32-anchor streams. Phase r uses the 16 angles (j + r/32)π/16 for j = 0,…,15 and r = 0,…,31. Separate columns test 512 directions iπ/512 and the gain 1 + 0.05 cos(2θ) at the original candidates. |
| `observed.csv` | A direct recount on the raw normalized pairs for each additional phase or gain case exceeding the 1% regret bound. Choices start at one. A bound above the threshold can coexist with low realized regret. |
| `extrema.csv` | Thirty histories. Scalar extrema and scalar residuals use all 80 known directions. The other two controls retain the union of component extrema or the component minima, maxima and endpoints per block. The two-sided test reduces the middle half of the record before adjoining the original prefix and suffix at 32 anchors. |

The decision scripts read the formal query tables. The two dictionary scripts read the serialized anchors, sum the closed costs and apply a three-point stack to the joined residuals. For exact planar anchor supports, successive support lines give the vertices of the symmetric polygon. The lower bound uses the smallest absolute projection on each contact segment and the upper bound uses the largest vertex projection. Both bounds include the stated numerical guard. The screening and aggregation script also checks the 800,640 eligible intervals and reports the shared-endpoint comparison.

## Quantization and historical load channels

```text
python quantize_benchmark.py .. run --bits 12
python quantize_benchmark.py .. run --bits 14
python quantize_benchmark.py .. run --bits 16
python channel_sensitivity.py .. run
python xy_blocks.py .. run
```

The three `quant*.csv` files cover the same 417 histories. The input paths and numerical SHA-256 digests come from `SOURCE_DATA_MAP.csv`. Each pair is translated by its first sample and divided by the larger of one and the largest absolute component of that sample. Each block of at most 512 samples uses a uniform grid between the component minima and maxima. Codes round to nearest with ties to even. Each stream has a 64-byte record header, 56 bytes per block and two packed codes per paired sample. Each block stores the maximum Euclidean reconstruction error and the total variation of the error with endpoint allowances. After readback, the complete decoded sequence supplies the direct point prediction. The stored error summaries yield cost intervals at both powers. Byte ratios use 64 + 16N as the reference. `cheaper_or_equal` compares the quantized bytes with the corresponding 32-anchor stream. The methods retain their respective measured sizes.

The historical files provide three moment components at 87.5 m. The primary pair uses columns 51 and 52, bending My and torque Mz. The separate bending pair uses columns 50 and 51, Mx and My. Column numbers start at one. The file `channels.csv` compares the two pairs using direct whole-record counts at the anchors. The file `xy_blocks.csv` uses the bending pair and includes actual serialization, ordered block composition and 14-bit quantization. Both files cover all 342 historical simulations in 23 groups. The stored values `anc_e` and `q14_e` are the maximum cost bounds, and `anc_b` and `q14_b` are the maximum of the per-power minimum regret bounds. `merge_rel` checks composition against direct counting at all anchors.

## Query timing

```text
python warm_queries.py .. run/warm --quant-check results/quant14.csv
```

The same 30 histories are used at batch sizes 1, 16 and 80. The Python benchmark starts from decoded data in memory and tests all six orders of the three methods after warm-up. The separate MATLAB timing of the cone decoder uses five repetitions on 96 prefix configurations. See [timing methods](WARM_QUERIES.md) and the individual and aggregate results under `results/warm`. Wall times depend on hardware and system load.

## Wind-tunnel measurements

Run both analyses offline with the two NetCDF files supplied in `wind_data`. Each experiment contains synchronized pairs of tower moments for three turbines.

```text
python external_validation/external_check.py wind_data run/external
python external_queries.py wind_data run/wind_timing
```

The first command writes `summary.csv` and `by_power.csv`. Reference values are in `external_validation`. The second writes timings, paired ratios, summaries and environment information. See the [measurement sources](wind_data/README.md), [input screening and channel definitions](external_validation/README.md) and [timing procedure](WARM_QUERIES.md). The supplied timings for the six turbine histories are in `results/wind_timing`.

## Conventions


All unmarked ratios, errors and bounds are fractions. The primary criteria require a 5% cost bound over 64 directions and a 1% regret bound over 16 candidates at both powers. Each power has its own choice unless a shared choice is explicitly evaluated. A history contributes once to each pass count. Directional checks, time repetitions and multiple turbines within one run are associated observations. Binary64 agreement is an empirical numerical check. The bounds in real arithmetic do not certify rounding error.

## Archive size and candidate choice

Run these commands in the extensions directory with the dependencies listed above. Give each command a new output directory and leave assertions enabled.

```text
python archive_comparisons.py .. run/archive_comparisons
python file_decisions.py .. run/file_decisions
```

The first calculation uses the 417 histories in `results/decision_analysis.csv`, the per-record query costs and intervals, the 30 paired histories in `results/warm/warm_outcomes.csv` and the corresponding primary archive streams. It reads the paired source data, packs and decodes each 14-bit stream and compares the selected choices and storage requirements. The 30 histories are the same at each block length.

- `directions.csv` and `direction_summary.csv` compare the 16 fixed choices, a single choice per history for both powers, and separate choices. R1 through R16 report the larger realized regret over powers 3 and 5. The first candidate has the largest pooled count within 1% at both powers. The shared choice minimizes the larger bound. The oracle uses direct costs.
- `blocks.csv` and `block_summary.csv` compare 128, 512 and 2,048 new samples per block. File sizes include a 64-byte header. For a block of n pairs and r residual values across the 32 anchors, the anchor stream uses 928 + 8r bytes and the 14-bit stream uses 56 + ceil(7n/2) bytes. The `smaller_blocks` column counts individual blocks using fewer bytes for anchors. The file comparison sums all blocks, including the final partial block.
- `timings.csv` and `timing_summary.csv` stratify the in-memory measurements by the two decision bounds and by both joint tests. At 512 samples per block the decision subset contains 30 histories. Five meet both the 1% decision and 5% cost bounds with both formats.

The second command times six calls per format, length and history. It measures the time from reading the archive to returning the choice and bound at each power. See [timing methods](WARM_QUERIES.md). The corresponding published tables are in `results/archive_comparisons` and `results/file_decisions`. Times depend on the computer and its workload. The reported pass counts use the numerical bounds, independently of timing.

## Four rules for the same archive

From the extensions directory, run the following commands in order with assertions enabled. Use a new destination for the first command and the same destination for the second.

~~~text
python direction_rules.py .. run/direction_rules
python direct_counts.py .. run/direction_rules
~~~

The first command reads the anchor streams for 512 new samples per block, composes their residuals, interpolates the cost roots and uses the stored cost intervals for every choice. It reads quantized file sizes from quant12.csv and quant14.csv in results. The second command computes three-point rainflow counts from the paired samples at all 80 query directions and 32 anchor directions. It reuses the interval endpoints when evaluating the harmonic and minimum-bound rules.

Reference tables are in results/direction_rules.

- choices.csv gives the one-based indices at powers 3 and 5 and the larger of the two realized regrets and of the two bounds as fractions. The linear and quad rules maximize interpolated roots, harmonic maximizes the harmonic mean of the cost endpoints, and cert minimizes the regret bound. Indices refer to the order within each grid. primary16 contains the 16 decision directions. common64 uses all 64 prediction directions. offset0 through offset3 take every fourth prediction direction starting at the indicated zero-based index. gain_cos_1pct multiplies the primary response at angle θ by 1 + 0.01 cos(2θ) before taking powers.
- comparison_summary.csv reports the numbers attaining the maximum at both powers within a relative tolerance of 1e-12, falling within 1% by direct count and meeting the 1% bound. Columns ending in _pct are percentages.
- storage.csv counts primary decisions meeting the 1% bound under cert and the subsets also requiring strictly fewer file bytes than the 12-bit and 14-bit formats.
- direct_counts.csv gives the maximum relative discrepancy over 80 directions and two powers per history and the realized regrets for the two full candidate grids at each anchor count. The same direct counts serve both anchor counts.
- file_choices.csv gives each complete archive size in bytes and the largest bounds over both powers. A16 and A32 denote 16 and 32 anchors, Q12 and Q14 denote 12-bit and 14-bit quantization. At 512 samples per block, decision_vs14 and decision_vs12 compare A16 with one quantizer for 16 primary candidates. The joint task in this table compares all four formats and adds 64 prediction directions. Each task retains the smallest eligible file for a history. Equal sizes favor a quantized file. The format identifier is in the file header.
- file_summary.csv sums file bytes, including headers, and counts each retained format. Savings are relative to the stated single format across all 417 histories. The retrospective comparison uses the fixed grids and stored bounds. Conversion time, temporary copies and filesystem allocation are outside the file sizes.

## Archive design

From the project root, use a fresh output directory to reproduce the finite-history construction and the comparisons with aligned scalar residues, different bit depths and alternative grids.

```text
python -B extensions/archive_design/run.py . archive_design_results
```

See the [analysis and data dictionary](archive_design/README.md). The entries for one required grid describe selection before querying the four alternatives. With five required grids the four alternatives also enter file selection. The [results by source](archive_design/results/matched.csv) compare storage under identical constraints.

## Estimates and continuation

Start from the project root. Use distinct, empty output paths and leave Python assertions enabled.

```text
python -B extensions/deployment/run.py . deployment_results
python -B extensions/physical_comparison/compare.py . physical_results
```

The [direction and continuation study](deployment/README.md) compares the two minimax rules on the same 32 anchors and 64 candidates (Corollary 1 and Table S13). It reconstructs the selected and peak costs, compares storage at fixed bit depths and tests appending a measured suffix to a stored prefix (Tables 7, 8 and S15–S16). The [bending and wind tunnel study](physical_comparison/README.md) evaluates the two tower bending moments and the six wind tunnel histories in Tables 7 and S15. Decisions use separate choices for powers 3 and 5.

The original set comprises 417 complete histories. The bending comparison changes the channels for the 342 historical simulations, and the continuation analysis uses the 72 measured windows from the original set. The six wind tunnel histories form a separate comparison. The three target fractions give 168 distinct combinations of window and split point. A file meeting the tolerance before the join is tested anew afterward.
