# Source attribution and third party data notices

The study includes the source material and numerical transformations identified below. These notices retain the terms associated with the source material. They do not assign a new license to the study's own code or results.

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

## Study implementation and required software

Dongfang Electric Wind Power Co., Ltd. and Goldwind Science & Technology Co., Ltd. provided data for the study. The historical lattice tower records retain the source filename, data columns, numerical precision and observation order. The local workstation directory is omitted from the first header line. The geometry routines in analysis/02_code/vendor/+fatigue_geometry are modules from this study.

MATLAB R2024b and Signal Processing Toolbox are required commercial dependencies and are not bundled. Python 3 with its standard library supports the independent mathematical verification. Optional figure PDF postprocessing uses pypdf and pypdfium2 installed separately. Install those optional Python libraries through their normal distribution channels and retain their own license terms. Their binaries are not redistributed in this package.

The historical simulations are redistributed with permission from the data providers. This permission does not assign an open licence to the underlying historical data. The reviewer repository is https://github.com/persistence2022/9-code-and-data.git. The supplied archives are the reference distribution for the article. The study code will be released under an open source license upon acceptance. Existing third-party terms apply to their respective materials.
