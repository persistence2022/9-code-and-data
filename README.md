# Rainflow costs and direction selection after joining archived load histories

This directory contains paired load histories, numerical inputs, analysis programs, results and editable figures. The [Python analyses](extensions/README.md) cover the waveform comparison, channel sensitivity, decisions and timing. See the [data sources and redistribution terms](THIRD_PARTY_DATA_NOTICES.md).

## Obtain the data

Install Git LFS before cloning the [repository](https://github.com/persistence2022/9-code-and-data.git). Use a short local path. Git LFS stores the two DTU HDF5 files and the two wind-tunnel NetCDF files. Download their contents before running the analyses.

```text
git lfs install
git clone https://github.com/persistence2022/9-code-and-data.git rainflow
cd rainflow
git lfs pull
```

For the archive distribution, extract all five ZIP files into the same empty directory. Open the resulting `Code_and_Data` directory. The archives include the full HDF5 and NetCDF files.

## Compute the results

The working directory in MATLAB is the directory containing `run_study.m`. MATLAB R2024b with Signal Processing Toolbox is required. The calculations use binary64 arithmetic on Windows PCWIN64 with MATLAB 24.2.0.2712019. Install Signal Processing Toolbox through the MATLAB installer or Add On Explorer. The default analyses use serial execution. The optional parallel implementation of the record loop requires Parallel Computing Toolbox.

```matlab
result = run_study('verify');
```

The verification run evaluates one historical simulation, one measured window and the OpenFAST series. It compares 48 metric rows with the supplied values, excluding elapsed times, and checks numerical identities and cache selection. The second argument is an optional new output directory. Each call uses a separate directory. Keep the source tree intact and allow several gigabytes of free space per full run.

| MATLAB call | Scientific output |
| --- | --- |
| `run_study('dtu')` | Decode the two original HDF5 containers, apply the gains, offsets and moment units, and check the two numerical inputs against their digests. |
| `run_study('formal')` | Screen 440 histories and evaluate 417 complete records, with the block length comparison on the eligible subset. |
| `run_study('exact')` | Count the first 64 observations of 32 records with three block lengths and evaluate 45 synthetic paths. |
| `run_study('gaps')` | Split 23 measured parent windows into 101 contiguous segments and evaluate each segment. |
| `run_study('shared')` | Compare disjoint blocks, shared endpoints and residual composition with whole histories. |
| `run_study('grid')` | Vary the anchor phase at two resolutions on 30 histories. |
| `run_study('mechanism')` | Separate the three increments of the waveform error bound on complete chronological errors. |
| `run_study('scale')` | Test covariance of support geometry at 33 amplitude scales. |
| `run_study('decisions')` | Compare point estimates, interval decisions and certified outcomes. |
| `run_study('contrasts')` | Evaluate the reversal example over 257 continuations and six powers, match vertex outcomes by history, omit one metadata group at a time and evaluate both tasks on each fixed direction set. |
| `run_study('diagnostics')` | Check support geometry and scale, compare decoders on 24 constructed cases and prepare the five high precision cases. |
| `run_study('query-times')` | Time warm queries on the same 96 decoded configurations in five paired repetitions. |
| `run_study('figures')` | Assemble the 12 main figures and six supplementary figures in `publication_figures`. |

The formal and exact modes start from the numerical inputs. The extensions read the corresponding supplied scientific results. The contrasts use the formal query rows and the phase experiment. Outputs from independent calls are separate. Each complete run produces 14,304 metric rows and 1,144,320 query rows. The primary comparison uses 64 future directions and 16 fixed candidates. The paired summaries require both powers, 3 and 5, for the same history. The same direction controls use either all 64 future directions or all 16 candidates for both tasks. The two dictionaries have different angular offsets.

## Inputs and associations

`SOURCE_DATA_MAP.csv` maps identifiers to numerical files. The input manifests in `analysis/00_data` retain source and numerical digests, sample counts, units and channels. The analysis reads paths relative to this directory tree. `analysis/01_protocol` contains the designs. `selection/03_pilot/selected_records.csv` supplies the fixed subset before the two DTU cases are added. The split labels in the input metadata describe the original source organization. No predictive model is fitted. Repeated directions, powers, blocks, phase rotations and timing trials remain associated with their records.

* `data/numerical/historical/raw` contains 342 historical simulations in 23 metadata groups. Each file retains the original source name on its first line without the workstation directory. All other header bytes and numerical rows are preserved. Time is column 1. At 87.5 m, columns 51 and 52 contain bending My and axial torque Mz (N m). The tower axis is z. Columns 50 and 51 supply orthogonal bending Mx and My for a separate sensitivity analysis. The source digest identifies the original export and the numerical digest identifies the distributed file.
* `data/numerical/external/windows` contains 95 prepared Björkö windows from one campaign. A time increment at least 3.01 times the parent median separates segments. The 72 complete windows enter the primary analysis. The remaining 23 parents retain their identities in the segment analysis. Derived segment input files are in `analysis/00_data/gap_segments`.
* `data/numerical/simulation` contains the prepared tower base moments for the fixed OpenFAST reference run.
* `analysis/00_data/external_source` holds the two original DTU containers and source material. The separate `external_numeric` directory contains decoded tower base moments in N m. The two operating cases share a model and seed.

## Derived results and computational comparisons

`analysis/04_results` separates the formal analysis, exact states, controls, contrasts and reference values. The formal table uses local candidate indices from 1 through 16. In the query files the first 64 rows of each method, budget, block length and power are future directions and the next 16 are decision candidates. For the anchor representation, `ReconstructionJ` is the harmonic cost estimate. For vertex archives it is the cost of the ordered retained vertices. The auxiliary vertex indices in the MAT files permit reconstruction of the aligned error history. The query payload is the corresponding binary stream. Storage counts include headers and block framing. The raw ZIP streams implement the lossless comparison.

The exact comparison uses seed 20261018 for synthetic inputs. The full record workflow uses seed 20261017. Measured times depend on the machine and workload. The complete record timings use one pass. Joint work for both exponents is counted once. The paired warm query comparison excludes construction and readback. Five repetitions are summarized by their median for the MATLAB prefix timings. The Python timing analysis uses all six method orders on 30 complete histories and separately on six wind-tunnel records. See [timing methods](extensions/WARM_QUERIES.md). The timing tables supply the values used in the figures.

## Independent calculations

Python 3.12 with the standard library supports the following commands. Run them with assertions enabled. The decimal calculation reads the selected binary64 inputs from the diagnostics directory. To evaluate a newly generated selection, run the copy of the script beside the new input JSON after the diagnostics mode completes.

```text
python theory/verify_mathematical_identities.py
python theory/check_contrasts.py
python analysis/diagnostics/decimal_diagnosis.py
```

The first command uses integer and rational arithmetic for the finite history identities, angular boundaries, envelopes, harmonic estimates and candidate regret. The second reconstructs the paired outcomes from query rows and tests the continuation formula with a three point stack. The last computes independent decimal references at 100 and 160 digits.

## Figures

The editable publication sources are in `figures/Figures`. The 17 MATLAB figures use data in `figures/Data` and programs in `analysis/02_code` and `figures/Programs`. The MATLAB assembly code applies the panel layouts and scientific notation. The workflow diagram is the native PowerPoint file `figures/Figures/Fig_01.pptx`. Its plotting inputs include the illustrative paired path and event angles. The chronological schematic for Supplementary Fig. S6(a) is in `figures/Programs/Fig_S06`. The corresponding geometry is supplied in `figures/Data/Fig_S06`. Microsoft PowerPoint is needed to edit these layouts.

To export supplied MATLAB figure objects directly, add `figures` to the MATLAB path and call `export_figures(outputDirectory)`. Python packages for the optional vector export step are listed in `figures/requirements_figure_exports.txt`. From the repository root, replace OUTPUT with the export directory and CHECKS with a separate output directory.

```text
python -m pip install -r figures/requirements_figure_exports.txt
python figures/finalize_vector_exports.py --figures OUTPUT --canvas figures/FIGURE_CANVAS.json --review CHECKS
```

The PDF and EMF canvas adjustment preserves the plotted coordinates. See `figures/FIGURE_STYLE.txt` for the color, line and symbol conventions.


## Reproducing the publication figures

The supplied vector PDFs in figures/Figures are the publication copies. Use the editable FIG files to regenerate data panels and the native PowerPoint sources for the workflow and the boundary schematic. Figure 1 combines retained vertices and blockwise scalar quantization under the paired waveform branch. The trace and quantization levels are illustrative. The graphical abstract uses the paired reversal construction and the joint pass counts from Table 3.

For a deterministic layout pass on the 17 quantitative figures, use the supplied vector inputs in figures/plot_inputs. They preserve the original coordinates for the plotting script. Run these commands in the extracted Code_and_Data folder with Python 3.12.

```text
python -m pip install numpy pymupdf
python figures/polish_plots.py figures/plot_inputs plots
```

This step adjusts whitespace, panel labels, legend order and the visibility of background grid lines. Original data, axes and values stay fixed. Re-exporting from another MATLAB version may change the internal structure of the PDF. Use the supplied input streams with this layout script. Full publication captions including editable mathematics are in Figure_Captions.docx supplied with the manuscript.

## Wind-tunnel analyses

Run the following commands from the repository root in a Python 3.12 environment with NumPy 2.3.5 and h5py 3.16.0. The two NetCDF inputs are in `extensions/wind_data`. Both analyses run offline. Use a new output directory for each run.

```text
cd extensions
python external_validation/external_check.py wind_data run/external
python external_queries.py wind_data run/wind_timing
```

The first command computes the performance of both archive methods for each of three turbines in two runs. The second measures query times on the same six histories. See the [data credits](extensions/wind_data/README.md), [screening rules](extensions/external_validation/README.md) and [timing protocol](extensions/WARM_QUERIES.md).

## Choosing an archive and a response

The [paired comparisons](extensions/README.md#archive-size-and-candidate-choice) reproduce the fixed and shared direction controls, compare 32 anchors with 14-bit quantization at three block lengths and stratify query times by the accuracy requirements. At 512 samples per block the 14-bit format was smaller for all 417 histories. At 2,048 samples per block the anchor format was smaller on all 30 histories in the block-length comparison. Both methods met the decision target on these 30 histories at each length. The joint test also requires the cost bound.

The [timing protocols](extensions/WARM_QUERIES.md) distinguish queries on decoded data from reading local files and selecting directions. Reference results are in `extensions/results/archive_comparisons` and `extensions/results/file_decisions`.

## Comparing selection rules

The [four selection rules](extensions/README.md#four-rules-for-the-same-archive) use the same stored information at each anchor count. The comparison separates the loss measured by direct counting from the bound available at selection time. For 16 anchors and 16 candidates, 412 of 417 histories met the 1% decision bound at both powers. Of these, 399 used fewer bytes than the 14-bit archive. All files in this comparison use 512 new samples per block. The per-history file comparison uses the same tolerance tests before comparing byte counts. For decisions alone, choosing between 16 anchors and 12-bit samples saved 6.73% relative to keeping every file at 12 bits. For the joint task with 16 or 32 anchors and 12 or 14 bits, the smallest eligible files used 12 bits on 385 histories and 14 bits on 32. See the [file comparisons](extensions/results/direction_rules/file_summary.csv).

## Archive selection and changes of direction

The [archive design study](extensions/archive_design/README.md) compares scalar residues aligned with the primary candidates, alternative numbers of anchors and quantization at different bit depths. It reproduces the finite-history construction in Theorem 1, the switching rule in Table S13 and the storage comparisons in Tables 6 and S14. The [matched totals](extensions/archive_design/results/matched.csv) use the same grid requirements for both choices of format. For all five grids, adding 4, 8, 16 or 32 anchors to the available 10-, 11- and 12-bit formats reduced the total from 10,015,955 to 6,422,085 bytes. All 417 histories met the 1% bound at both powers. When only the primary grid determined the file, 12 histories exceeded 1% on an alternative grid.

## Estimates and continuation

Start from the project root. Use distinct, empty output paths and leave Python assertions enabled.

```text
python -B extensions/deployment/run.py . deployment_results
python -B extensions/physical_comparison/compare.py . physical_results
```

The [direction and continuation study](extensions/deployment/README.md) compares the two minimax rules on the same 32 anchors and 64 candidates (Corollary 1 and Table S13). It reconstructs the selected and peak costs, compares storage at fixed bit depths and tests appending a measured suffix to a stored prefix (Tables 7, 8 and S15–S16). The [bending and wind tunnel study](extensions/physical_comparison/README.md) evaluates the two tower bending moments and the six wind tunnel histories in Tables 7 and S15. Decisions use separate choices for powers 3 and 5.

The original set comprises 417 complete histories. The bending comparison changes the channels for the 342 historical simulations, and the continuation analysis uses the 72 measured windows from the original set. The six wind tunnel histories form a separate comparison. The three target fractions give 168 distinct combinations of window and split point. A file meeting the tolerance before the join is tested anew afterward.
