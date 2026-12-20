# External wind tunnel check

The two NetCDF inputs and their [data credits](../wind_data/README.md) are included in `../wind_data`.

## Data credit and scope

Filippo Campagnolo, H. Doruk Aktan, Davide Bortolin, Simone Tamaro,
Franz Volker Mühle and Carlo Luigi Bottasso released both datasets
in February 2026 on Zenodo under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

* [Wind Tunnel Benchmark Dataset for Wind Farm Control Strategies on
  a Three-Turbine Farm](https://doi.org/10.5281/zenodo.18723855) contains
  SteadyWindDir.zip (110,107,273,259 bytes). Test 1 is a nominal 60 s
  low-turbulence experiment with a fixed turntable and deliberate yaw
  misalignment. The first turbine has a listed yaw offset of −38°.
* [Wind Tunnel Dataset of Wind Farm Power Boosting and Active Power
  Control under Unsteady Wind Direction (Three-Turbine Farm)](https://doi.org/10.5281/zenodo.18743431)
  contains UnsteadyWindDir.zip (73,380,709,533 bytes). Test 1 is a nominal
  600 s moderate-turbulence experiment with greedy control and a dynamically
  varying turntable angle.

Run descriptions are from the first data row of TestMatrix.xlsx in each
Zenodo record. The accompanying article is Campagnolo et al.,
[Experimental wind tunnel dataset of wake and turbine measurements for
wind farm control](https://doi.org/10.5194/wes-11-4005-2026), Wind Energy
Science 11 (2026), 4005–4040. Section 2.2.2 distinguishes NS/EW sensors
fixed relative to the turntable from yaw-rotating FA/SS sensors. Each pair
is analyzed in its structural frame. The unsteady test rotates with respect
to the laboratory. Neither signal pair has been transformed to rotor-aligned
loads. Information about the reference frame and units comes from the
article, which documents these quantities for the selected pair.

For each archive the unchanged member DATA_test_1.nc supplies the unfiltered
variables /WTsData/WT1/Tower/NS and /WTsData/WT1/Tower/EW, and their
WT2 and WT3 counterparts. They are tower-base bending moments in N m.
The 250 Hz time grid is /Time[::10]. No interpolation, smoothing, demeaning
by block, thrust conversion or extrapolation to a full-scale asset is used.
The derived summaries reflect edge screening, common scaling, projection,
rainflow reduction, block encoding and interval evaluation.

## Reproduce

Run the following commands from `Code_and_Data/extensions` with Python 3.12.16, NumPy 2.3.5 and h5py 3.16.0. Choose a fresh output directory for each analysis. The two bundled files support offline analysis.

```text
python external_validation/external_check.py wind_data run/external
python external_queries.py wind_data run/wind_timing
```

The first command produces `summary.csv` and `by_power.csv`. The second uses the distributed versions of these tables and the [timing protocol](../WARM_QUERIES.md) to benchmark all six turbine histories. The reported timings are in `../results/wind_timing`.

To obtain the same inputs directly from Zenodo, run `python external_validation/fetch.py run/cache` and replace `wind_data` with `run/cache` in the two commands above. The fetcher requests only the relevant ZIP directories and member byte ranges. Both analyses compare the input file digests with the published package values before evaluation.

## Selection and screening

The two runs and the analysis settings were fixed after examining the archive directories and study documentation, before reading the experimental signals. The analysis was exploratory. Each series contributes the first numbered test. We assessed each available WT1, WT2 and WT3 pair separately. An ineligible pair had no replacement.

The original screen required all nominal rows to contain finite paired observations. Inspecting the steady run showed that both channels were missing in the first row on all three turbines. Before computing any rainflow costs or compression results, and before examining the unsteady signals, we specified a second screen for both runs. It removes only leading or trailing rows where both components are missing. The retained series must have at least two samples, finite synchronized observations and strictly increasing timestamps with maximum spacing below 3.01 times the median. No internal gap was filled or bridged. The original screen and retained lengths are reported separately in `summary.csv`.

Each retained series uses its first observed pair as the origin and the larger of one and the maximum absolute component of that pair as the scale. Both methods count open records with nonstrict four-point comparisons, half cycles on the terminal residual and powers 3 and 5. Each block contains at most 512 new samples. The 32 anchors are kπ/32. The 64 cost directions are (i + √2/10)π/64 and the 16 candidates are (j + √3/10)π/16. Each index starts at zero. The cost and regret criteria are 5% and 1% at both powers.

## Interpretation

All errors, bounds and byte ratios are fractions. summary.csv reports
one row per turbine per run. by_power.csv separates both methods and both
exponents. Each regret bound is minimized independently over the 16
candidates for its own exponent. The maximum across both exponents is
reported. The harmonic errors and realized regrets in by_power.csv use
the interval estimates and decisions. The additional quant14_max_direct_error
in summary.csv compares the decoded waveform with the full record.
The two nominal tests constitute the experimental units. Treat the three
rotors in a run as associated observations.

The Python implementation builds and decodes both binary streams in memory.
The anchor header has the same size as the research implementation and
distinct magic bytes. Each block includes a four-byte payload length,
28 header bytes, 32 binary64 angles, 64 binary64 closed costs, 32 residual
lengths and binary64 residual values. Each complete record has a 64-byte
header. The Q14 stream packs two 14-bit component values per sample, with
56 bytes per block and a 64-byte record header. Q14 pointwise errors are
measured during encoding. The maximum norm of the error and its total
variation, including endpoint allowances, provide a bound after decoding.
The raw byte reference is 64 + 16 N. All streams omit explicit timestamps.
Positions use the observed sample order.

All intervals are evaluated in binary64 arithmetic at each method’s actual storage cost.

## Outcomes

The four rightmost columns give percentages. Cost is the largest bound over 64 directions
and both powers. Storage is the fraction of the paired binary64 reference,
including the header. Bold cost values exceed the 5% criterion.

| Run | Turbine | Samples | Anchor cost | Q14 cost | Anchor storage | Q14 storage |
|---|---|---:|---:|---:|---:|---:|
| Steady | WT1 | 14,999 | **14.1074** | 0.1198 | 49.0535 | 22.5959 |
| Steady | WT2 | 14,999 | **11.8452** | 0.1268 | 59.9213 | 22.5959 |
| Steady | WT3 | 14,999 | 2.9470 | 0.1453 | 49.5534 | 22.5959 |
| Unsteady | WT1 | 150,000 | **7.8074** | 0.1806 | 55.6072 | 22.5607 |
| Unsteady | WT2 | 150,000 | 3.0906 | 0.1232 | 52.2929 | 22.5607 |
| Unsteady | WT3 | 150,000 | 2.6930 | 0.1298 | 49.4183 | 22.5607 |

Both methods identified a maximizing candidate with a zero regret bound
at both powers on all six records. Among the three unsteady records
passing the original screen, two anchor archives and all three Q14 archives
met both criteria. For the additional edge-trimmed steady records, one
anchor archive and all three Q14 archives passed. All 1,920 intervals
(two methods, six records, two powers and 80 queries) covered the
direct binary64 costs. The maximum relative difference between composed
and directly counted anchor costs was 1.45 × 10⁻¹⁴ or less.

Q14 used fewer bytes and gave tighter cost bounds in each of the six comparisons. The two runs differed in control settings, turbulence, inflow direction and duration.
