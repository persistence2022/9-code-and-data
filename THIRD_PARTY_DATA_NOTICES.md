# Source attribution and third party data notices

The following sources supplied the inputs and govern redistribution of their derivatives.

## Björkö measured campaign

Sara Fogelström, Håkan Johansson, Ola Carlson, Martin Hofsäß, Oliver Bischoff, Yuriy Marykovskiy and Imad Abdallah. Björkö Wind Turbine Version 1 (45kW) high frequency Structural Health Monitoring (SHM) data. Zenodo, version v3, 2023. https://doi.org/10.5281/zenodo.8230330

The official Zenodo record and API identify Creative Commons Attribution 4.0 International, CC BY 4.0. License terms are available at https://creativecommons.org/licenses/by/4.0/

The package contains 95 prepared windows identified as external in SOURCE_DATA_MAP.csv and their analysis derivatives. The paired tower base channels are TMBNS and TMBEW from B1_CL4_100.csv. Changes comprise channel and window selection, numerical CSV preparation, common coordinate normalization during analysis, and separation of 23 parent windows at the registered gaps into 101 observed segments. Original timestamps and parent associations are retained. The attribution applies to those source data and their derivatives. Source attribution follows the applicable terms.

## OpenFAST regression reference

OpenFAST developers. r-test, 5MW_Land_DLL_WTurb regression baseline. Fixed commit dd5feaaaa500ba7283140107806300d551cff0a7. https://github.com/OpenFAST/r-test/tree/dd5feaaaa500ba7283140107806300d551cff0a7/glue-codes/openfast/5MW_Land_DLL_WTurb

The LICENSE file at this exact commit states Apache License 2.0. Its complete unmodified text accompanies this package in LICENSES/OpenFAST_Apache_2.0.txt. The complete recursive tree at the same commit contains no NOTICE file. The license is available at https://raw.githubusercontent.com/OpenFAST/r-test/dd5feaaaa500ba7283140107806300d551cff0a7/LICENSE

The package contains the prepared OPENFAST_LAND_001 numerical series and its analysis derivatives. Changes comprise decoding the pre-existing regression output, selection of time and TwrBsMxt/TwrBsMyt channels, conversion from kN m to N m, CSV serialization, and common coordinate normalization during analysis. Source and numerical digests are retained in the manifest. The analysis uses the previously generated regression output. OpenFAST software is obtained separately from its official distribution.

## DTU response database

Mads Greve Pedersen, Jennifer Rinker, Jan Becker Høgsberg and Isaac Farreras Alcover. IEA-15MW-RWT-Monopile HAWC2 Response Database. Technical University of Denmark, version 3, 2025. https://doi.org/10.11583/DTU.24460090.v3

The retained official version 3 metadata identifies Creative Commons Attribution 4.0 International, CC BY 4.0. License terms are available at https://creativecommons.org/licenses/by/4.0/

The package contains two selected original HDF5 containers for startup and shutdown with seed S34001, the separately stored decoded moment series, source documentation, and analysis derivatives. The HDF5 containers preserve the original source bytes. Changes in the numerical derivatives comprise channel selection, GTSDF gain and offset decoding, conversion from kN m to N m, CSV serialization, and common coordinate normalization during analysis. The operations share a model and seed. The external manifest links each decoded input to its original container. The source authors' attribution applies to the selected data and their derivatives. Source attribution follows the applicable terms.

## Historical lattice tower simulations

Dongfang Electric Wind Power Co., Ltd. and Goldwind Science & Technology Co., Ltd. provided the historical records and authorized redistribution. Permission to redistribute these files does not assign an open licence to the underlying data. Each text file preserves the source filename, numerical precision, column order and sample order. The first line omits the workstation path.

## Wind-tunnel measurements

The two NetCDF files in `extensions/wind_data` contain the first test of each of two three-turbine experiments. The [data credits](extensions/wind_data/README.md) identify the original Zenodo datasets and their CC BY 4.0 terms. The [analysis description](extensions/external_validation/README.md) documents the channel selection and handling of missing endpoints.

## Software dependencies

The geometry functions in `analysis/02_code/vendor/+fatigue_geometry` are part of the study code. MATLAB R2024b, Signal Processing Toolbox and the Python packages listed in the [installation and analysis instructions](README.md) are installed separately under their respective licences.
