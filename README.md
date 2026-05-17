# Climate Scenario Generation Tools

R scripts for generating future climate scenarios by modifying precipitation and temperature data at daily and subdaily time scales through monthly delta shifts combined with either drought simulation or precipitation stretching.

---

## Table of Contents

- [Overview](#overview)
- [Repository Contents](#repository-contents)
- [Daily Scenario Generation](#daily-scenario-generation)
  - [simulate_daily_drought.r](#simulate_daily_droughtr)
  - [stretch_daily_precipitation.R](#stretch_daily_precipitationr)
- [Subdaily Scenario Generation](#subdaily-scenario-generation)
  - [generate_subdaily_weather_scenario.r](#generate_subdaily_weather_scenarior)
- [Input Data Files](#input-data-files)
- [Output File Structure](#output-file-structure)
- [Complete Workflow Examples](#complete-workflow-examples)
- [Requirements](#requirements)
- [Acknowledgements](#acknowledgements)
- [License](#license)

---

## Overview

This repository provides tools for generating climate scenarios at both daily and subdaily time scales. The workflow consists of two stages:

1. **Daily Scenario Generation**: Apply monthly delta shifts and either drought simulation or extreme event stretching to daily weather data
2. **Subdaily Scenario Generation**: Apply the daily scenario transformations to subdaily (hourly or sub-hourly) weather data

All transformations preserve mass balance and provide comprehensive metadata tracking.

> **Important**: The subdaily script (`generate_subdaily_weather_scenario.r`) expects the daily scenario CSV to contain specific column names (`OriginalPrecipitation`, `DeltaShiftPrecipitation`, `ScenarioPrecipitation`, etc.). These columns are produced by `simulate_daily_drought.r` but **not** by `stretch_daily_precipitation.R`, which uses a different output format. If using the stretch script as input to the subdaily script, a column-renaming step is required. See [Complete Workflow Examples](#complete-workflow-examples) for details.

---

## Repository Contents

### R Scripts

- **`simulate_daily_drought.r`**: Generates daily drought scenarios with climate change projections
- **`stretch_daily_precipitation.R`**: Generates daily extreme precipitation scenarios with climate change projections
- **`generate_subdaily_weather_scenario.r`**: Applies daily scenario transformations to subdaily time series

### Documentation

The `documentation/` directory contains PDF documentation for each script:

- **`SimulateDailyDrought_Documentation.pdf`**: Full documentation for `simulate_daily_drought.r`
- **`stretchDailyPrecipitation_Documentation.pdf`**: Full documentation for `stretch_daily_precipitation.R`
- **`GenerateSubDailyWeatherScenario - Documentation.pdf`**: Full documentation for `generate_subdaily_weather_scenario.r`

### Example Files

The `exampleFiles/` directory contains example input data files and pre-generated example outputs:

**Input data files:**
- **`short.csv`**: Example daily weather data (30 years, 1991-2020)
- **`daily_weather.csv`**: Alternative example daily weather data (30 years, 1991-2020)
- **`monthly_delta_shifts.csv`**: Example monthly climate change projections
- **`droughtSeasons.csv`**: Reference file defining which months are treated as spring/summer (drought) and fall/winter seasons
- **`short_hourly_demo.csv`**: Example subdaily (hourly) weather data for use with the subdaily scenario script

**Example output directories:**
- **`exampleFiles/drought/`**: Example outputs from `simulate_daily_drought.r`
- **`exampleFiles/stretch/`**: Example outputs from `stretch_daily_precipitation.R`

---

## Daily Scenario Generation

### simulate_daily_drought.r

Combines monthly delta shifts (climate change projections) with drought simulation in a two-stage transformation process.

#### Description

This script performs a two-stage transformation:
1. **Stage 1 - Delta Shifts**: Applies monthly precipitation percentage changes and temperature offsets to simulate climate change projections
2. **Stage 2 - Drought Simulation**: Redistributes spring/summer precipitation (March-August) to fall/winter months (September-February), scaled by a drought factor

The drought seasons are defined internally: months 3-8 are treated as spring/summer and months 9-2 as fall/winter. The `droughtSeasons.csv` file in `exampleFiles/` documents these season definitions for reference.

#### Parameters

```r
drought_simulation_with_shifts(
  input_file     = "short.csv",                    # Input daily weather data
  output_file    = "daily_weather_scenario.csv",   # Output CSV file
  delta_file     = "monthly_delta_shifts.csv",     # Monthly delta shifts
  drought_factor = 0.75                            # Fraction of spring/summer precipitation retained (0-1)
)
```

#### Input File Formats

**Main input file (e.g., short.csv):**
- `date`: Date in YYYY-MM-DD format (other common formats also supported)
- `precipitaition` (or `precipitation`): Daily precipitation values (mm) — scripts handle column name variations case-insensitively
- `air_temperature` (or `temperature`): Daily air temperature values (degrees C)

**Monthly delta shifts file (e.g., monthly_delta_shifts.csv):**
- `Month`: Integer 1-12 (January through December)
- `PPctChange`: Precipitation percent change for each month
- `Toffset`: Temperature offset in degrees C for each month

#### Usage Example

```r
source("simulate_daily_drought.r")

# Moderate drought scenario (25% spring/summer reduction)
result <- drought_simulation_with_shifts(
  input_file     = "exampleFiles/short.csv",
  output_file    = "daily_weather_scenario.csv",
  delta_file     = "exampleFiles/monthly_delta_shifts.csv",
  drought_factor = 0.75
)

# Severe drought scenario (50% spring/summer reduction)
result <- drought_simulation_with_shifts(
  input_file     = "exampleFiles/short.csv",
  output_file    = "severe_drought.csv",
  delta_file     = "exampleFiles/monthly_delta_shifts.csv",
  drought_factor = 0.5
)
```

---

### stretch_daily_precipitation.R

Combines monthly delta shifts (climate change projections) with precipitation stretching to intensify extreme precipitation events.

#### Description

This script performs a two-stage transformation:
1. **Stage 1 - Delta Shifts**: Applies monthly precipitation percentage changes and temperature offsets
2. **Stage 2 - Precipitation Stretching**: Stretches precipitation above a threshold percentile using an exponential function with four optimized parameters (a, b, c, d) to maintain mass balance

#### Parameters

```r
stretch_precipitation(
  daily_weather_file   = "daily_weather.csv",                  # Input daily weather data
  monthly_offsets_file = "monthly_delta_shifts.csv",           # Monthly delta shifts
  output_file          = "stretched_precipitation_output.csv", # Output CSV file
  threshold            = 75,                                   # Threshold percentile (0-100)
  stretch_factor       = 20,                                   # Maximum stretch percentage (>= 0)
  initial_params       = c(1.0, 1.0, 1.0, 1.0),               # Initial values for a, b, c, d
  tolerance            = 0.01                                  # Convergence tolerance (1%)
)
```

> **Note**: The default input file name for this script (`daily_weather.csv`) differs from the example file used by `simulate_daily_drought.r` (`short.csv`). Update the `CONFIGURATION SECTION` at the top of the script or pass file paths explicitly when calling the function.

#### Input File Formats

**Main input file (e.g., daily_weather.csv or short.csv):**
- `date`: Date in YYYY-MM-DD format (other common formats also supported)
- `precipitation` (or `p`): Precipitation values (mm)
- `temperature` (or `air_temperature`): Temperature values (degrees C)

**Monthly offsets file (e.g., monthly_delta_shifts.csv):**
- `Month`: Integer 1-12 representing calendar months
- `PPctChange`: Precipitation percent change
- `TOffset`: Temperature offset in degrees C

**Optional input JSON file:**
- If a file named `<daily_weather_file_basename>.json` exists in the same directory as the input CSV, its contents are loaded and carried into the output JSON. For example, if `daily_weather_file = "short.csv"`, the script looks for `short.json`.
- Fields defined in the input JSON (e.g., `scenario_info.scenario_name`, `scenario_info.stretch_value`) are preserved in the output JSON.
- Computed sections (`input_files`, `output_files`, `monthly_offsets_applied`, `user_parameters`, `optimized_parameters`, `precipitation_results`, `temperature_results`, `data_summary`, `scenario_info.date_created`) are always written fresh and override any matching keys from the input JSON.

#### Usage Example

```r
source("stretch_daily_precipitation.R")

# Extreme precipitation intensification scenario
result <- stretch_precipitation(
  daily_weather_file   = "exampleFiles/short.csv",
  monthly_offsets_file = "exampleFiles/monthly_delta_shifts.csv",
  output_file          = "daily_weather_scenario.csv",
  threshold            = 95,     # 95th percentile threshold
  stretch_factor       = 50      # 50% stretch for extreme events
)

# Moderate extreme event scenario
result <- stretch_precipitation(
  daily_weather_file   = "exampleFiles/short.csv",
  monthly_offsets_file = "exampleFiles/monthly_delta_shifts.csv",
  output_file          = "moderate_extreme_scenario.csv",
  threshold            = 90,     # 90th percentile
  stretch_factor       = 25      # 25% maximum stretch
)
```

This script can also be run directly from the command line:

```bash
# Basic command-line usage
Rscript stretch_daily_precipitation.R <threshold> <stretch_factor>

# Full command-line usage with all arguments
Rscript stretch_daily_precipitation.R <threshold> <stretch_factor> <daily_file> <offsets_file> <output_file>

# Example
Rscript stretch_daily_precipitation.R 95 50 exampleFiles/short.csv exampleFiles/monthly_delta_shifts.csv daily_weather_scenario.csv
```

#### Methodology

- **Delta shifts**: Applied first to modify baseline climate
- **Cumulative distribution**: Calculated for non-zero precipitation values (z-values 0-100)
- **Exponential stretch function**: Smooth transition using optimized parameters a, b, c, d
- **Formula for z >= threshold (high precipitation)**:
  - `x = (z - t) / (100 - t)`
  - `p' = p_offset + (p_offset x (s/100) x x^d)`
- **Formula for z < threshold (low precipitation) - exponential form**:
  - `x = z / t`
  - `p' = p_offset x exp(-c x (x^a x (1-x)^b))`
  - The exponential form guarantees `p'` is always positive for all parameter values
- **Mass balance**: Iterative optimization ensures `sum(p') = sum(p_offset)` within tolerance
- **Optimization**: Nelder-Mead method adjusts parameters a, b, c, d to achieve mass balance

---

## Subdaily Scenario Generation

### generate_subdaily_weather_scenario.r

Takes a subdaily time series and applies daily scenario transformations to create subdaily climate scenarios.

#### Description

This script applies the transformations from a daily weather scenario to subdaily (hourly or sub-hourly) weather data. It:
1. Reads subdaily weather data with DateTime stamps
2. Reads daily weather scenario data (from `simulate_daily_drought.r`)
3. Matches subdaily records to daily scenarios by date
4. Applies proportional transformations to subdaily precipitation and temperature
5. Generates subdaily scenario output with comprehensive metadata

> **Compatibility note**: This script expects daily scenario input columns named `OriginalPrecipitation`, `DeltaShiftPrecipitation`, `OriginalTemperature`, `DeltaShiftTemperature`, and `ScenarioPrecipitation`. These are produced directly by `simulate_daily_drought.r`. If using output from `stretch_daily_precipitation.R`, the columns must be renamed before use (see [Complete Workflow Examples](#complete-workflow-examples)).

#### Parameters

```r
generate_subdaily_weather_scenario(
  subdaily_file     = "short_subdaily.csv",           # Input subdaily data
  daily_shifts_file = "dailyWeatherScenario.csv",     # Daily scenario from previous step
  output_csv        = "subDailyWeatherScenario.csv",  # Output subdaily CSV
  output_json       = "subDailyWeatherScenario.json", # Output metadata JSON
  daily_json_file   = "dailyWeatherScenario.json"     # Daily scenario metadata
)
```

#### Input File Format

**Subdaily input file (e.g., short_hourly_demo.csv):**
- `DateTime` (or `date_time`): Timestamp in `YYYY-MM-DD HH:MM:SS` or `YYYY-MM-DD HH:MM` format
- `Precipitation` (or `precipitation`): Subdaily precipitation values (mm)
- `Temperature` (or `air_temperature`): Subdaily temperature values (degrees C)

**Daily scenario file (from `simulate_daily_drought.r`):**
- `Date`: Date in YYYY-MM-DD format
- `OriginalPrecipitation`: Original daily precipitation
- `DeltaShiftPrecipitation`: Delta-shifted daily precipitation
- `OriginalTemperature`: Original daily temperature
- `DeltaShiftTemperature`: Delta-shifted daily temperature
- `ScenarioPrecipitation`: Final scenario daily precipitation

#### Usage Example

```r
source("generate_subdaily_weather_scenario.r")

# Basic usage with defaults
result <- generate_subdaily_weather_scenario()

# Custom parameters
result <- generate_subdaily_weather_scenario(
  subdaily_file     = "exampleFiles/short_hourly_demo.csv",
  daily_shifts_file = "dailyWeatherScenario.csv",
  output_csv        = "subDailyWeatherScenario.csv",
  output_json       = "subDailyWeatherScenario.json",
  daily_json_file   = "dailyWeatherScenario.json"
)
```

#### Methodology

The subdaily scenario generation applies the daily transformations proportionally:

**For Precipitation:**
- Extracts the date from each subdaily timestamp
- Matches to corresponding daily scenario
- For subdaily timesteps with precipitation > 0:
  - Calculates daily ratio: `daily_delta_ratio = DailyDeltaShift / DailyOriginal`
  - Applies to subdaily: `SubdailyDeltaShift = SubdailyOriginal x daily_delta_ratio`
  - Calculates scenario ratio: `daily_scenario_ratio = DailyScenario / DailyOriginal`
  - Applies to subdaily: `SubdailyScenario = SubdailyOriginal x daily_scenario_ratio`

**For Temperature:**
- Calculates daily temperature adjustment: `adjustment = DailyDeltaShift - DailyOriginal`
- Applies same adjustment to all subdaily timesteps on that date:
  - `SubdailyDeltaShift = SubdailyOriginal + adjustment`

This approach ensures that:
- Subdaily patterns are preserved (e.g., diurnal temperature cycles, precipitation timing)
- Daily totals match the daily scenario
- All transformations applied at the daily scale propagate to subdaily data

#### Output Columns

**CSV Output:**
- `DateTime`: Subdaily timestamp
- `OriginalPrecipitation`: Original subdaily precipitation
- `DeltaShiftPrecipitation`: Delta-shifted subdaily precipitation
- `OriginalTemperature`: Original subdaily temperature
- `DeltaShiftTemperature`: Delta-shifted subdaily temperature
- `ScenarioPrecipitation`: Final scenario subdaily precipitation

**JSON Metadata:**
- Inherits all metadata from the daily scenario (scenario type, parameters, delta shifts)
- Adds subdaily-specific information:
  - Total subdaily records processed
  - DateTime range
  - Precipitation and temperature summaries
  - Input/output file references

---

## Input Data Files

All example input data files are located in the `exampleFiles/` directory.

### short.csv / daily_weather.csv

Example climate data files containing daily precipitation and temperature observations.

**Format:**
- `date`: Date in YYYY-MM-DD format
- `precipitation` (note: `short.csv` uses the column name `precipitaition` — scripts handle this spelling variation case-insensitively)
- `air_temperature`: Daily air temperature values in degrees C

**Data Range:** Both files contain 10,958 rows of daily observations spanning 30 years (1991-2020)

### monthly_delta_shifts.csv

Example monthly climate change delta values for precipitation and temperature adjustments.

**Format:**
- `Month`: Integer 1-12 (January through December)
- `PPctChange`: Precipitation percent change for each month
- `Toffset`: Temperature offset in degrees C for each month

**Example values:**
```
Month,PPctChange,Toffset
1,10,1
2,10,1
3,5,1
4,5,1
5,5,1
6,-10,1
7,-10,1
8,-10,1
9,0,1
10,0,1
11,10,1
12,10,1
```

### droughtSeasons.csv

Reference file documenting the seasonal definitions used by `simulate_daily_drought.r`. The script treats months 3-8 as spring/summer (drought) and months 9-2 as fall/winter (receiving redistributed precipitation). January and February are attributed to the previous hydrological year's fall/winter season.

**Format:**
- `month`: Integer 1-12
- `droughtFlag`: 1 = spring/summer (drought) month, 0 = fall/winter month
- `addToPreviousYear`: 1 = month is attributed to the previous hydrological year's fall/winter season, 0 = no adjustment

### short_hourly_demo.csv

Example subdaily (hourly) weather data for use with `generate_subdaily_weather_scenario.r`.

**Format:**
- `date_time`: Timestamp in `YYYY-MM-DD HH:MM` format
- `precipitation`: Hourly precipitation values (mm)
- `air_temperature`: Hourly temperature values (degrees C)

**Data Range:** Contains hourly observations covering the same 30-year period as the daily data files (262,992 rows)

---

## Output File Structure

### simulate_daily_drought.r Outputs

**CSV Output Columns:**
1. `Date`: Date of observation
2. `OriginalPrecipitation`: Original precipitation values from input file
3. `DeltaShiftPrecipitation`: Precipitation after applying monthly delta shifts
4. `OriginalTemperature`: Original temperature values from input file
5. `DeltaShiftTemperature`: Temperature after applying monthly offsets
6. `ScenarioPrecipitation`: Final scenario precipitation (drought-adjusted)

**JSON Metadata (`dailyWeatherScenario.json`):**
- Scenario information (type, name, date created, parameters)
- Input/output file paths
- Monthly delta shifts applied
- Summary statistics (date range, years processed, totals, means)
- Transformation results (mass balance verification)
- Drought scaling factors by year

See `exampleFiles/drought/` for example outputs.

### stretch_daily_precipitation.R Outputs

**CSV Output Columns:**
1. `date`: Date of observation
2. `temperature`: Original temperature values
3. `precipitation`: Original precipitation values
4. `t_offset`: Temperature after applying monthly offsets
5. `p_offset`: Precipitation after applying monthly delta shifts
6. `z`: Cumulative distribution percentile (0-100) for non-zero precipitation days
7. `x`: Stretch factor applied
8. `stretched_precipitation`: Final scenario precipitation (stretched)

**JSON Metadata (`<output_file_basename>.json`):**
- Scenario information (date created, and any fields carried over from optional input JSON)
- Input/output file paths
- Monthly offsets applied (per month)
- User parameters (threshold, stretch factor)
- Optimized parameters (a, b, c, d)
- Precipitation results (original total, shifted total, stretched total, convergence error)
- Temperature results (original mean, shifted mean, mean change)
- Data summary (total days processed, date range)

See `exampleFiles/stretch/` for example outputs.

> **Note on column compatibility**: The stretch script output columns (`date`, `precipitation`, `p_offset`, `stretched_precipitation`, etc.) differ from the column names expected by `generate_subdaily_weather_scenario.r`. A renaming step is required when chaining these scripts — see [Example 3](#example-3-extreme-precipitation-scenario-daily--subdaily) below.

### Subdaily Scenario Outputs

**CSV Output Columns:**
1. `DateTime`: Subdaily timestamp
2. `OriginalPrecipitation`: Original subdaily precipitation
3. `DeltaShiftPrecipitation`: Delta-shifted subdaily precipitation
4. `OriginalTemperature`: Original subdaily temperature
5. `DeltaShiftTemperature`: Delta-shifted subdaily temperature
6. `ScenarioPrecipitation`: Final scenario subdaily precipitation

**JSON Metadata:**
- All metadata from the daily scenario JSON
- Subdaily-specific generation information
- Subdaily summary statistics
- DateTime range and record counts

---

## Complete Workflow Examples

### Example 1: Drought Scenario (Daily to Subdaily)

```r
# Step 1: Generate daily drought scenario
source("simulate_daily_drought.r")
daily_result <- drought_simulation_with_shifts(
  input_file     = "exampleFiles/short.csv",
  output_file    = "daily_weather_scenario.csv",
  delta_file     = "exampleFiles/monthly_delta_shifts.csv",
  drought_factor = 0.75  # 25% spring/summer reduction
)

# Step 2: Apply to subdaily data
source("generate_subdaily_weather_scenario.r")
subdaily_result <- generate_subdaily_weather_scenario(
  subdaily_file     = "exampleFiles/short_hourly_demo.csv",
  daily_shifts_file = "daily_weather_scenario.csv",
  output_csv        = "subdaily_weather_scenario.csv",
  output_json       = "subdaily_weather_scenario.json"
)
```

### Example 2: Extreme Precipitation Scenario (Daily only)

```r
# Generate daily extreme precipitation scenario
source("stretch_daily_precipitation.R")
daily_result <- stretch_precipitation(
  daily_weather_file   = "exampleFiles/short.csv",
  monthly_offsets_file = "exampleFiles/monthly_delta_shifts.csv",
  output_file          = "daily_weather_scenario.csv",
  threshold            = 95,
  stretch_factor       = 50
)
```

### Example 3: Extreme Precipitation Scenario (Daily to Subdaily)

The stretch script output CSV columns differ from what `generate_subdaily_weather_scenario.r` expects. A column-renaming step is required before passing stretch output to the subdaily script. The stretch script's JSON output can, however, be passed directly to the subdaily script via `daily_json_file`.

```r
# Step 1: Generate daily extreme precipitation scenario
source("stretch_daily_precipitation.R")
stretch_result <- stretch_precipitation(
  daily_weather_file   = "exampleFiles/short.csv",
  monthly_offsets_file = "exampleFiles/monthly_delta_shifts.csv",
  output_file          = "stretch_daily_raw.csv",
  threshold            = 95,
  stretch_factor       = 50
)

# Step 2: Rename CSV columns to match the format expected by the subdaily script
stretch_daily <- read.csv("stretch_daily_raw.csv")
names(stretch_daily)[names(stretch_daily) == "date"]                    <- "Date"
names(stretch_daily)[names(stretch_daily) == "precipitation"]           <- "OriginalPrecipitation"
names(stretch_daily)[names(stretch_daily) == "p_offset"]                <- "DeltaShiftPrecipitation"
names(stretch_daily)[names(stretch_daily) == "temperature"]             <- "OriginalTemperature"
names(stretch_daily)[names(stretch_daily) == "t_offset"]                <- "DeltaShiftTemperature"
names(stretch_daily)[names(stretch_daily) == "stretched_precipitation"] <- "ScenarioPrecipitation"
write.csv(stretch_daily, "dailyWeatherScenario.csv", row.names = FALSE)

# Step 3: Apply to subdaily data
# The stretch JSON (stretch_daily_raw.json) can be passed directly as daily_json_file
source("generate_subdaily_weather_scenario.r")
subdaily_result <- generate_subdaily_weather_scenario(
  subdaily_file     = "exampleFiles/short_hourly_demo.csv",
  daily_shifts_file = "dailyWeatherScenario.csv",
  output_csv        = "subDailyWeatherScenario.csv",
  output_json       = "subDailyWeatherScenario.json",
  daily_json_file   = "stretch_daily_raw.json"
)
```

### Example 4: Multiple Scenarios

```r
source("simulate_daily_drought.r")
source("stretch_daily_precipitation.R")

# Scenario 1: Moderate drought
drought_moderate <- drought_simulation_with_shifts(
  input_file     = "exampleFiles/short.csv",
  output_file    = "moderate_drought.csv",
  delta_file     = "exampleFiles/monthly_delta_shifts.csv",
  drought_factor = 0.75
)

# Scenario 2: Severe drought
drought_severe <- drought_simulation_with_shifts(
  input_file     = "exampleFiles/short.csv",
  output_file    = "severe_drought.csv",
  delta_file     = "exampleFiles/monthly_delta_shifts.csv",
  drought_factor = 0.5
)

# Scenario 3: Extreme precipitation
extreme_precip <- stretch_precipitation(
  daily_weather_file   = "exampleFiles/short.csv",
  monthly_offsets_file = "exampleFiles/monthly_delta_shifts.csv",
  output_file          = "extreme_precip.csv",
  threshold            = 95,
  stretch_factor       = 50
)

# Apply drought scenarios to subdaily data (compatible directly)
source("generate_subdaily_weather_scenario.r")

subdaily_moderate <- generate_subdaily_weather_scenario(
  subdaily_file     = "exampleFiles/short_hourly_demo.csv",
  daily_shifts_file = "moderate_drought.csv",
  output_csv        = "subdaily_moderate_drought.csv"
)

subdaily_severe <- generate_subdaily_weather_scenario(
  subdaily_file     = "exampleFiles/short_hourly_demo.csv",
  daily_shifts_file = "severe_drought.csv",
  output_csv        = "subdaily_severe_drought.csv"
)

# For the stretch scenario, rename columns first (see Example 3)
```

---

## Requirements

**R Version:** R 3.5.0 or higher recommended

**R Packages:**
- `lubridate`: For flexible date and datetime parsing (automatically installed if missing)
- `jsonlite`: For JSON metadata output (automatically installed if missing)

**Base R:** The scripts use base R functions for optimization (`optim`), data manipulation, and CSV I/O.

**Installation:**
All required packages are automatically installed when running the scripts if they are not already present.

---

## Notes

### General Features

- **Case-insensitive column matching**: All scripts handle column name variations (e.g., "Precipitation", "precipitation", "precipitaition")
- **Flexible date parsing**: Multiple date/datetime formats are supported
- **Mass balance preservation**: All precipitation transformations preserve total precipitation sums
- **Comprehensive metadata**: All scripts produce JSON metadata files tracking parameters, transformations, and quality metrics
- **Automatic package installation**: Scripts install required packages if missing

### Data Requirements

- **Daily data**: Must contain date, precipitation, and temperature columns
- **Subdaily data**: Must contain datetime timestamp, precipitation, and temperature columns
- **Monthly delta shifts**: Must contain 12 rows (one per month) with precipitation percent change and temperature offset

### Temporal Resolution

- **Daily scenarios**: Work with any daily time series
- **Subdaily scenarios**: Work with any subdaily resolution (hourly, 15-minute, etc.)
- **Timestep matching**: Subdaily data is matched to daily scenarios by date component

### Quality Assurance

- All scripts include extensive error checking and informative error messages
- Mass balance verification is performed and reported in JSON metadata
- Convergence metrics are tracked for optimization-based methods (stretch script)
- Summary statistics are calculated and reported for validation

---

## Acknowledgements

This work was partially funded by:

- The **FORMAS/JPI Water FESTiVAL** project
- The **FORMAS PUDDLEJUMP** project

---

## License

See LICENSE file for licensing information (GNU Lesser General Public License v2.1).

---

## Citation

When using these tools in publications, please cite:

```
Climate Scenario Generation Tools
R scripts for generating daily and subdaily climate scenarios
GitHub: https://github.com/martynfutter/PrecipitationStretchesAndDroughts
```

---

## Support and Contact

For questions, issues, or contributions, please open an issue on the GitHub repository.
