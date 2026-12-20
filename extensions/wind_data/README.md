# Test 1 tower measurements

Filippo Campagnolo, H. Doruk Aktan, Davide Bortolin, Simone Tamaro, Franz Volker Mühle and Carlo Luigi Bottasso published both datasets through Zenodo in 2026. The files are distributed under the [Creative Commons Attribution 4.0 International license](https://creativecommons.org/licenses/by/4.0/).

- `steady_1.nc` (36,115,340 bytes) is the member `DATA_test_1.nc` of `SteadyWindDir.zip` in [Wind Tunnel Benchmark Dataset for Wind Farm Control Strategies on a Three-Turbine Farm](https://doi.org/10.5281/zenodo.18723855).
- `unsteady_1.nc` (392,893,772 bytes) is the member `DATA_test_1.nc` of `UnsteadyWindDir.zip` in [Wind Tunnel Dataset of Wind Farm Power Boosting and Active Power Control under Unsteady Wind Direction (Three-Turbine Farm)](https://doi.org/10.5281/zenodo.18743431).

Both files have been renamed to distinguish the experiments. Their contents are unchanged. The analysis extracts the paired tower-base bending moments for each turbine, removes the leading missing pair from the steady run, translates and scales the retained histories, and computes directional costs and bounds. The [analysis guide](../external_validation/README.md) describes these operations.

Please cite the relevant datasets and the accompanying paper by Campagnolo et al., [Experimental wind tunnel dataset of wake and turbine measurements for wind farm control](https://doi.org/10.5194/wes-11-4005-2026), *Wind Energy Science* 11 (2026), 4005–4040.
