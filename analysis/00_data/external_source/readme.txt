Title of the dataset:
IEA-15MW-RWT-Monopile HAWC2 Response Database

Version of dataset:
Version 1.0, posted 2024-05-01
- First online version
Version 2.0, posted 2025-04-24
- Altered the rotation sensors to quarternions
- Stored non-converged HAWC2 output filesfrom DLC in seperate .zip folder (DLC72_CNV_failed.zip)
- Updated documentation
Version 3.0, posted 2025-05-05
- Updated documentation - references 

Creators (include contact and ORCID):
Mads Greve Pedersen	, madg@dtu.dk	, ORCID: 0000-0003-1061-8923
Jenni Rinker		, rink@dtu.dk	, ORCID: 0000-0002-1122-1891

Contributors:
Isaac Farreras Alcover	, ifal@cowi.com
Jan Høgsberg		, jahog@dtu.dk	, ORCID: 0000-0002-1098-3245

Related publication:
...

Background/references:
[1] Evan Gaertner, Jennifer Rinker, Latha Sethuraman, Benjamin Anderson, Frederik Zahle,
and Garrett Barter. IEA Wind TCP Task 37: Definition of the IEA 15 MW Offshore
Reference Wind Turbine. Technical report, 2020.
[2] IEAWindTask37/IEA-15-240-RWT: 15MW reference wind turbine repository developed
in conjunction with IEA Wind. Version 1.1.6.
[3] DHI. Energy Island North Sea, Metocean Site Conditions Assessment, Part A: Data Basis
– Measurements and Models, 2023-06-28. 2023
[4] DHI. Energy Island North Sea, Metocean Assessment, Part B: Data Analyses – Energy
Island, 2023-08-09. 2023.
[5] DHI. Energy Island North Sea, Metocean Assessment, Part C: Data Analyses – Wind
Farm Area, 2023-08-09. 2023.

Description:
The IEA-15MW-RWT-Monopile HAWC2 Response Database contains simulated aeroelastic response data for the IEA 15 MW Reference Wind Turbine with monopile foundation, [1, 2]. 
The purpose of the database is to provide open access to realistic wind turbine response data, environmental data, and operational data that researchers across different institutions can use freely for whatever purpose they see fit.
The content of the database and its background are described in the document IEA-15MW-RWT-Monopile HAWC2 Response Database.pdf, found in this dataset.

Keywords:
HAWC2, Aeroelastic Model, Wind Energy, Wind Turbine, Offshore Wind Turbine, OWT, Monopile, IEA 15 MW Reference Wind Turbine, Data, Response Data, Time Series Data, Simulated Data.

Spatial coverage:
Irrelevant for this dataset.

Temporal coverage:
Varies depending on the simulation. Please see IEA-15MW-RWT-Monopile HAWC2 Response Database.pdf found in this dataset.

This dataset contains the following files:
- readme.txt
- IEA-15MW-RWT-Monopile HAWC2 Response Database.pdf			-	Description of content of the IEA-15MW-RWT HAWC2 Response Database.
- HAWC2.zip								- 	Model files, input files, and available scripts for reading and selecting channels.
- DLC12_wavedir-22_LAT.zip						-	Result files for Design load case 1.2, with wave direction -22.5 degrees relative to nacelle direction and a mean water level at lowest astronomical tide.
- DLC12_wavedir000_LAT.zip						-	Result files for Design load case 1.2, with wave direction  00.0 degrees relative to nacelle direction and a mean water level at lowest astronomical tide.
- DLC12_wavedir022_LAT.zip						-	Result files for Design load case 1.2, with wave direction +22.5 degrees relative to nacelle direction and a mean water level at lowest astronomical tide.
- DLC12_wavedir-22_MSL.zip						-	Result files for Design load case 1.2, with wave direction -22.5 degrees relative to nacelle direction and a mean water level at mean sea level.
- DLC12_wavedir000_MSL.zip						-	Result files for Design load case 1.2, with wave direction  00.0 degrees relative to nacelle direction and a mean water level at mean sea level.
- DLC12_wavedir022_MSL.zip						-	Result files for Design load case 1.2, with wave direction +22.5 degrees relative to nacelle direction and a mean water level at mean sea level.
- DLC12_wavedir-22_HAT.zip						-	Result files for Design load case 1.2, with wave direction -22.5 degrees relative to nacelle direction and a mean water level at highest astronomical tide.
- DLC12_wavedir000_HAT.zip						-	Result files for Design load case 1.2, with wave direction  00.0 degrees relative to nacelle direction and a mean water level at highest astronomical tide.
- DLC12_wavedir022_HAT.zip						-	Result files for Design load case 1.2, with wave direction +22.5 degrees relative to nacelle direction and a mean water level at highest astronomical tide.
- DLC24.zip								-	Result files for Design load case 2.4.
- DLC31.zip								-	Result files for Design load case 3.1.
- DLC41.zip								-	Result files for Design load case 4.1.
- DLC64_LAT.zip								-	Result files for Design load case 6.4, at a mean water level at lowest astronomical tide.
- DLC64_MSL.zip								-	Result files for Design load case 6.4, at a mean water level at mean sea level.
- DLC64_HAT.zip								-	Result files for Design load case 6.4, at a mean water level at highest astronomical tide.
- DLC72_CNV_failed.zip							-	Result files for Design load case 7.2, where the simulation failed to converge.
- DLC72_LAT_lockedrotor00.zip						-	Result files for Design load case 7.2, at a mean water level at lowest astronomical tide and a rotor locked at  0 degrees azimuth angle.
- DLC72_LAT_lockedrotor30.zip						-	Result files for Design load case 7.2, at a mean water level at lowest astronomical tide and a rotor locked at 30 degrees azimuth angle.
- DLC72_LAT_lockedrotor60.zip						-	Result files for Design load case 7.2, at a mean water level at lowest astronomical tide and a rotor locked at 60 degrees azimuth angle.
- DLC72_LAT_lockedrotor90.zip						-	Result files for Design load case 7.2, at a mean water level at lowest astronomical tide and a rotor locked at 90 degrees azimuth angle.
- DLC72_MSL_lockedrotor00.zip						-	Result files for Design load case 7.2, at a mean water level at mean sea level and a rotor locked at  0 degrees azimuth angle.
- DLC72_MSL_lockedrotor30.zip           				-	Result files for Design load case 7.2, at a mean water level at mean sea level and a rotor locked at 30 degrees azimuth angle.
- DLC72_MSL_lockedrotor60.zip           				-	Result files for Design load case 7.2, at a mean water level at mean sea level and a rotor locked at 60 degrees azimuth angle.
- DLC72_MSL_lockedrotor90.zip           				-	Result files for Design load case 7.2, at a mean water level at mean sea level and a rotor locked at 90 degrees azimuth angle.
- DLC72_HAT_lockedrotor00.zip           				-	Result files for Design load case 7.2, at a mean water level at highest astronomical tide and a rotor locked at  0 degrees azimuth angle.
- DLC72_HAT_lockedrotor30.zip           				-	Result files for Design load case 7.2, at a mean water level at highest astronomical tide and a rotor locked at 30 degrees azimuth angle.
- DLC72_HAT_lockedrotor60.zip           				-	Result files for Design load case 7.2, at a mean water level at highest astronomical tide and a rotor locked at 60 degrees azimuth angle.
- DLC72_HAT_lockedrotor90.zip           				-	Result files for Design load case 7.2, at a mean water level at highest astronomical tide and a rotor locked at 90 degrees azimuth angle.

The files contained in the dataset are described in - IEA-15MW-RWT-Monopile HAWC2 Response Database.pdf

Explanation of variables:
The variables in the dataset are described in - IEA-15MW-RWT-Monopile HAWC2 Response Database.pdf

Methods, materials and software:
HAWC2  		- Time marching simulation.
Python		- Reading result files and selecting output channels to post process.
MS excel  	- channels overview and wave input data. 
*.htc 		- Model files.
*.hdf5		- Result files.

Funding:
The database is developed as part of the industrial PhD project: 
- Data-driven Identification of Structural Degradation for Life Extension and Management of Offshore Wind Turbines 
which is funded partly by: 
- Inovation Fund Denmark, grant number 1155-00008B
- COWIfonden	  	, grant number C-153.01

How to cite this data:
Mads Greve Pedersen, Jennifer Rinker, Jan Høgsberg, and Isaac Alcover Farreras. IEA-15MW-RWT-Monopile HAWC2 Response Database, 2025. https://doi.org/10.11583/DTU.24460090.v3
This dataset is published under the CC BY 4.0 (Attribution) license.
This license allows reusers to distribute, remix, adapt, and build upon the material in any medium or format, so long as attribution is given to the creator.