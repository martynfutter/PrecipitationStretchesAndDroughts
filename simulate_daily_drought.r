# ===================================================================
# Drought Simulation with Delta Shifts
# ===================================================================
# This script applies monthly delta shifts (temperature offsets and 
# precipitation percentage changes) followed by drought simulation
# (redistributing precipitation from drought months to wet months).
#
# Season definitions are now read from a user-supplied CSV file with
# three columns:
#   month             - integer 1-12
#   droughtFlag       - 1 = remove precipitation from this month,
#                       0 = add precipitation to this month
#   addToPreviousYear - 1 = attribute this month to the previous
#                       season-year (e.g. Jan/Feb), 0 = current year
#
# Author: Modified version with user-defined season file
# Date: 2025
# ===================================================================

# Function to parse dates flexibly
parse_date_flexible <- function(date_strings) {
  if (!require(lubridate)) {
    install.packages("lubridate")
    library(lubridate)
  }
  
  dates <- as.Date(date_strings, format = "%Y-%m-%d")
  if (sum(is.na(dates)) > 0.5 * length(dates)) {
    dates <- parse_date_time(date_strings, 
                            orders = c("ymd", "mdy", "dmy", "ymd HMS", "mdy HMS"))
    dates <- as.Date(dates)
  }
  
  return(dates)
}

# Main function
drought_simulation_with_shifts <- function(input_file    = "short.csv",
                                           output_file   = "dailyWeatherScenario.csv",
                                           delta_file    = "MonthlyDeltaShifts.csv",
                                           season_file   = "droughtSeasons.csv",
                                           drought_factor = 0.75) {
  
  # Load required libraries
  if (!require(lubridate)) {
    install.packages("lubridate")
    library(lubridate)
  }
  if (!require(jsonlite)) {
    install.packages("jsonlite")
    library(jsonlite)
  }
  
  cat("=== DROUGHT SIMULATION WITH DELTA SHIFTS ===\n")
  cat("This function applies a two-stage transformation:\n")
  cat("  Stage 1: Monthly delta shifts (climate change projections)\n")
  cat("  Stage 2: Drought simulation (user-defined seasonal precipitation redistribution)\n\n")
  
  # ===================================================================
  # Validate parameters
  # ===================================================================
  if (!is.character(input_file) || !is.character(output_file) ||
      !is.character(delta_file) || !is.character(season_file)) {
    stop("File paths must be character strings.")
  }
  
  if (drought_factor < 0 || drought_factor > 1) {
    stop("drought_factor must be between 0 and 1")
  }
  
  for (f in c(input_file, delta_file, season_file)) {
    if (!file.exists(f)) stop(paste("File not found:", f))
  }
  
  # ===================================================================
  # Read and validate season definition file
  # ===================================================================
  cat("Reading season definitions from:", season_file, "\n")
  season_def <- read.csv(season_file, stringsAsFactors = FALSE)
  
  # Case-insensitive column matching
  snames <- names(season_def)
  month_scol  <- snames[grep("^month$",             snames, ignore.case = TRUE)]
  drought_col <- snames[grep("^droughtflag$",       snames, ignore.case = TRUE)]
  prev_col    <- snames[grep("^addtopreviousyear$", snames, ignore.case = TRUE)]
  
  if (length(month_scol) == 0 || length(drought_col) == 0 || length(prev_col) == 0) {
    stop("Season file must contain columns: 'month', 'droughtFlag', 'addToPreviousYear' (case insensitive)")
  }
  
  # Standardise column names
  names(season_def)[names(season_def) == month_scol[1]]  <- "month"
  names(season_def)[names(season_def) == drought_col[1]] <- "droughtFlag"
  names(season_def)[names(season_def) == prev_col[1]]    <- "addToPreviousYear"
  
  season_def$month             <- as.integer(season_def$month)
  season_def$droughtFlag       <- as.integer(season_def$droughtFlag)
  season_def$addToPreviousYear <- as.integer(season_def$addToPreviousYear)
  
  if (!all(season_def$month %in% 1:12)) {
    stop("Season file 'month' column must contain integers 1-12")
  }
  if (!all(season_def$droughtFlag %in% c(0, 1))) {
    stop("Season file 'droughtFlag' column must contain only 0 or 1")
  }
  if (!all(season_def$addToPreviousYear %in% c(0, 1))) {
    stop("Season file 'addToPreviousYear' column must contain only 0 or 1")
  }
  if (nrow(season_def) != 12) {
    stop("Season file must contain exactly 12 rows (one per month)")
  }
  
  # Derive month vectors from the definition file
  drought_months  <- season_def$month[season_def$droughtFlag == 1]        # precipitation removed
  wet_months      <- season_def$month[season_def$droughtFlag == 0]        # precipitation added
  prev_year_months <- season_def$month[season_def$addToPreviousYear == 1] # attributed to prior season-year
  
  cat("Drought months (precipitation reduced):   ", paste(drought_months,  collapse = ", "), "\n")
  cat("Wet months    (precipitation increased):  ", paste(wet_months,     collapse = ", "), "\n")
  cat("Months attributed to previous season-year:", paste(prev_year_months, collapse = ", "), "\n\n")
  
  if (length(drought_months) == 0) stop("No drought months defined (droughtFlag == 1) in season file")
  if (length(wet_months)     == 0) stop("No wet months defined (droughtFlag == 0) in season file")
  
  # ===================================================================
  # Read input weather data
  # ===================================================================
  cat("Reading input file:", input_file, "\n")
  data <- read.csv(input_file, stringsAsFactors = FALSE)
  
  if (nrow(data) == 0) stop("Input file is empty")
  
  # Case-insensitive column matching
  date_col   <- names(data)[grep("^date$",              names(data), ignore.case = TRUE)]
  precip_col <- names(data)[grep("^precip",             names(data), ignore.case = TRUE)]
  temp_col   <- names(data)[grep("temperature|^temp$",  names(data), ignore.case = TRUE)]
  
  if (length(date_col)   == 0) stop("Could not find 'date' column in the input file")
  if (length(precip_col) == 0) stop("Could not find 'precipitation' column in the input file")
  if (length(temp_col)   == 0) stop("Could not find 'temperature' column in the input file")
  
  date_col   <- date_col[1]
  precip_col <- precip_col[1]
  temp_col   <- temp_col[1]
  
  cat("Using columns:", date_col, ",", precip_col, ", and", temp_col, "\n")
  
  # Parse and standardise
  data$Date           <- parse_date_flexible(data[[date_col]])
  data$precipitation  <- as.numeric(data[[precip_col]])
  data$air_temperature <- as.numeric(data[[temp_col]])
  
  # Remove invalid rows
  invalid <- is.na(data$Date) | is.na(data$precipitation) | is.na(data$air_temperature)
  if (any(invalid)) {
    cat("Warning: Removing", sum(invalid), "rows with invalid/missing data\n")
    data <- data[!invalid, ]
  }
  
  data$Year  <- year(data$Date)
  data$Month <- month(data$Date)
  
  # ===================================================================
  # Read monthly delta shifts
  # ===================================================================
  cat("Reading monthly delta shifts from:", delta_file, "\n")
  delta_shifts <- read.csv(delta_file, stringsAsFactors = FALSE)
  
  delta_names <- names(delta_shifts)
  month_dcol <- delta_names[grep("^month$",      delta_names, ignore.case = TRUE)]
  ppct_col   <- delta_names[grep("^ppctchange$", delta_names, ignore.case = TRUE)]
  toff_col   <- delta_names[grep("^toff",        delta_names, ignore.case = TRUE)]
  
  if (length(month_dcol) == 0 || length(ppct_col) == 0 || length(toff_col) == 0) {
    stop("Delta shifts file must contain 'Month', 'PPctChange', and 'Toffset' columns (case insensitive)")
  }
  
  names(delta_shifts)[grep("^month$",      names(delta_shifts), ignore.case = TRUE)] <- "Month"
  names(delta_shifts)[grep("^ppctchange$", names(delta_shifts), ignore.case = TRUE)] <- "PPctChange"
  names(delta_shifts)[grep("^toff",        names(delta_shifts), ignore.case = TRUE)] <- "Toffset"
  
  # ===================================================================
  # STEP 1: Apply delta shifts
  # ===================================================================
  cat("\nApplying delta shifts...\n")
  
  data$precipitation_ds   <- data$precipitation
  data$air_temperature_ds <- data$air_temperature
  
  for (i in seq_len(nrow(data))) {
    month_shifts <- delta_shifts[delta_shifts$Month == data$Month[i], ]
    if (nrow(month_shifts) == 0) next
    
    pct_change  <- month_shifts$PPctChange[1]
    temp_offset <- month_shifts$Toffset[1]
    
    # Precipitation: only modify wet days
    if (data$precipitation[i] > 0) {
      data$precipitation_ds[i] <- data$precipitation[i] * (100 + pct_change) / 100
    }
    
    # Temperature: modify every day
    data$air_temperature_ds[i] <- data$air_temperature[i] + temp_offset
  }
  
  cat("Delta shifts applied successfully.\n")
  cat("Original total precipitation:      ", round(sum(data$precipitation,    na.rm = TRUE), 4), "\n")
  cat("Delta-shifted total precipitation: ", round(sum(data$precipitation_ds, na.rm = TRUE), 4), "\n")
  cat("Original mean temperature:         ", round(mean(data$air_temperature,    na.rm = TRUE), 4), "\n")
  cat("Delta-shifted mean temperature:    ", round(mean(data$air_temperature_ds, na.rm = TRUE), 4), "\n")
  
  # ===================================================================
  # STEP 2: Apply drought simulation using user-defined season file
  # ===================================================================
  cat("\nApplying drought simulation using season definitions from:", season_file, "\n")
  
  # Assign season label to each day based on droughtFlag
  data$Season <- ifelse(data$Month %in% drought_months, "droughtMonths", "wetMonths")
  
  # Assign season-year: months flagged addToPreviousYear == 1 are
  # attributed to the prior year's season group
  data$SeasonYear <- ifelse(data$Month %in% prev_year_months,
                            data$Year - 1,
                            data$Year)
  
  # Seasonal totals of delta-shifted precipitation
  seasonal_totals <- aggregate(precipitation_ds ~ SeasonYear + Season,
                               data = data, FUN = sum, na.rm = TRUE)
  
  # Reshape to wide format
  seasonal_wide <- reshape(seasonal_totals,
                           idvar    = "SeasonYear",
                           timevar  = "Season",
                           direction = "wide")
  
  # Rename reshaped columns to short, predictable names
  if ("precipitation_ds.droughtMonths" %in% names(seasonal_wide)) {
    names(seasonal_wide)[names(seasonal_wide) == "precipitation_ds.droughtMonths"] <- "droughtMonths_total"
  } else {
    seasonal_wide$droughtMonths_total <- 0
  }
  
  if ("precipitation_ds.wetMonths" %in% names(seasonal_wide)) {
    names(seasonal_wide)[names(seasonal_wide) == "precipitation_ds.wetMonths"] <- "wetMonths_total"
  } else {
    seasonal_wide$wetMonths_total <- 0
  }
  
  seasonal_wide[is.na(seasonal_wide)] <- 0
  
  # Amount of precipitation to shift away from drought months
  seasonal_wide$p2shift <- seasonal_wide$droughtMonths_total * (1 - drought_factor)
  
  # Initialise drought-adjusted columns
  data$drought_precipitation_ds <- data$precipitation_ds
  data$drought_scaling_factor   <- 1.0
  
  # Process each season-year
  for (yr in unique(seasonal_wide$SeasonYear)) {
    year_data <- seasonal_wide[seasonal_wide$SeasonYear == yr, ]
    if (nrow(year_data) == 0) next
    
    p2shift          <- year_data$p2shift
    wetMonths_total  <- year_data$wetMonths_total
    
    # --- Reduce drought-month precipitation ---
    drought_mask <- data$SeasonYear == yr & data$Season == "droughtMonths"
    if (sum(drought_mask) > 0) {
      data$drought_precipitation_ds[drought_mask] <-
        data$precipitation_ds[drought_mask] * drought_factor
      data$drought_scaling_factor[drought_mask] <- drought_factor
    }
    
    # --- Redistribute removed amount to wet-month days that have precipitation ---
    wet_mask <- data$SeasonYear == yr &
                data$Season == "wetMonths" &
                data$precipitation_ds > 0
    
    if (sum(wet_mask) > 0 && wetMonths_total > 0 && p2shift > 0) {
      wet_indices <- which(wet_mask)
      for (i in wet_indices) {
        day_proportion <- data$precipitation_ds[i] / wetMonths_total
        added_amount   <- p2shift * day_proportion
        data$drought_precipitation_ds[i] <-
          data$precipitation_ds[i] + added_amount
        data$drought_scaling_factor[i] <-
          data$drought_precipitation_ds[i] / data$precipitation_ds[i]
      }
    }
  }
  
  cat("Drought simulation applied successfully.\n")
  
  # ===================================================================
  # STEP 3: Build output data frame
  # ===================================================================
  output_data <- data.frame(
    Date                    = data$Date,
    OriginalPrecipitation   = data$precipitation,
    DeltaShiftPrecipitation = data$precipitation_ds,
    OriginalTemperature     = data$air_temperature,
    DeltaShiftTemperature   = data$air_temperature_ds,
    ScenarioPrecipitation   = data$drought_precipitation_ds
  )
  
  write.csv(output_data, output_file, row.names = FALSE)
  cat("Output CSV written to:", output_file, "\n")
  
  # ===================================================================
  # STEP 4: Summary statistics and console output
  # ===================================================================
  total_original_precip    <- sum(data$precipitation,            na.rm = TRUE)
  total_ds_precip          <- sum(data$precipitation_ds,         na.rm = TRUE)
  total_drought_ds_precip  <- sum(data$drought_precipitation_ds, na.rm = TRUE)
  mean_original_temp       <- mean(data$air_temperature,         na.rm = TRUE)
  mean_ds_temp             <- mean(data$air_temperature_ds,      na.rm = TRUE)
  mass_balance_ds          <- abs(total_ds_precip - total_drought_ds_precip)
  
  drought_days      <- sum(data$Season == "droughtMonths")
  drought_wet_days  <- sum(data$Season == "droughtMonths" & data$precipitation_ds > 0)
  wet_days          <- sum(data$Season == "wetMonths")
  wet_precip_days   <- sum(data$Season == "wetMonths"     & data$precipitation_ds > 0)
  
  spring_factors <- data$drought_scaling_factor[data$Season == "droughtMonths"]
  winter_factors <- data$drought_scaling_factor[data$Season == "wetMonths" &
                                                 data$precipitation_ds > 0]
  
  cat("\n=== DROUGHT SIMULATION WITH DELTA SHIFTS SUMMARY ===\n")
  cat("Input file:             ", input_file,    "\n")
  cat("Delta shifts file:      ", delta_file,    "\n")
  cat("Season definition file: ", season_file,   "\n")
  cat("Output file:            ", output_file,   "\n")
  cat("Drought factor:         ", drought_factor, "\n")
  cat("Total records processed:", nrow(output_data), "\n")
  cat("Date range:", as.character(min(data$Date)), "to", as.character(max(data$Date)), "\n")
  cat("Years processed:", min(data$Year), "to", max(data$Year), "\n")
  
  cat("\n--- Delta Shifts ---\n")
  cat("Original total precipitation:       ", round(total_original_precip, 4), "\n")
  cat("Delta-shifted total precipitation:  ", round(total_ds_precip, 4), "\n")
  cat("Original mean temperature:          ", round(mean_original_temp, 4), "\n")
  cat("Delta-shifted mean temperature:     ", round(mean_ds_temp, 4), "\n")
  
  cat("\n--- Drought Simulation ---\n")
  cat("Drought months (days / wet days):  ", drought_days, "/", drought_wet_days, "\n")
  cat("Wet months    (days / wet days):   ", wet_days,     "/", wet_precip_days,  "\n")
  cat("Drought-month scaling factor:      ", round(mean(spring_factors, na.rm = TRUE), 4), "\n")
  if (length(winter_factors) > 0) {
    cat("Wet-month scaling factor (mean):   ", round(mean(winter_factors, na.rm = TRUE), 4), "\n")
    cat("Wet-month scaling factor (min/max):",
        round(min(winter_factors, na.rm = TRUE), 4), "/",
        round(max(winter_factors, na.rm = TRUE), 4), "\n")
  }
  cat("Delta-shifted total precipitation: ", round(total_ds_precip, 4), "\n")
  cat("Scenario total precipitation:      ", round(total_drought_ds_precip, 4), "\n")
  cat("Mass balance difference:           ", round(mass_balance_ds, 6), "\n")
  cat("Mass balance preserved (<= 0.001): ", mass_balance_ds <= 0.001, "\n")
  
  # ===================================================================
  # STEP 5: Write JSON metadata
  # ===================================================================
  
  # Store monthly delta shifts
  monthly_deltas <- list()
  for (m in 1:12) {
    monthly_deltas[[paste0("Month_", m)]] <- list(
      PPctChange = delta_shifts$PPctChange[delta_shifts$Month == m],
      Toffset    = delta_shifts$Toffset[delta_shifts$Month == m]
    )
  }
  
  # Season definition summary for JSON
  season_definition_json <- list(
    drought_months   = as.list(drought_months),
    wet_months       = as.list(wet_months),
    prev_year_months = as.list(prev_year_months)
  )
  
  # Drought scaling factors by year
  scaling_by_year <- list()
  for (yr in sort(unique(data$Year))) {
    yr_mask    <- data$Year == yr & data$Season == "wetMonths"
    fw_factor  <- mean(data$drought_scaling_factor[yr_mask], na.rm = TRUE)
    scaling_by_year[[length(scaling_by_year) + 1]] <- list(
      year              = as.integer(yr),
      wet_months_factor = round(fw_factor, 6)
    )
  }
  
  metadata <- list(
    scenario_info = list(
      scenario_type           = "Drought",
      scenario_name           = "Drought Simulation with Delta Shifts",
      date_created            = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
      drought_reduction_factor = drought_factor
    ),
    input_files = list(
      input_file         = input_file,
      delta_shifts_source = delta_file,
      season_file        = season_file
    ),
    output_files = list(
      csv_file      = output_file,
      metadata_file = "dailyWeatherScenario.json"
    ),
    season_definition          = season_definition_json,
    monthly_delta_shifts_applied = monthly_deltas,
    summary_statistics = list(
      total_records_processed = nrow(output_data),
      date_range_start        = as.character(min(data$Date)),
      date_range_end          = as.character(max(data$Date)),
      years_processed_min     = min(data$Year),
      years_processed_max     = max(data$Year)
    ),
    delta_shifts_results = list(
      original_total_precipitation        = round(total_original_precip, 4),
      delta_shifted_total_precipitation   = round(total_ds_precip, 4),
      precipitation_change_from_delta_shifts = round(total_ds_precip - total_original_precip, 4),
      precipitation_change_percent        = round((total_ds_precip - total_original_precip) /
                                                    total_original_precip * 100, 2),
      original_mean_temperature           = round(mean_original_temp, 4),
      delta_shifted_mean_temperature      = round(mean_ds_temp, 4),
      temperature_change_from_delta_shifts = round(mean_ds_temp - mean_original_temp, 4)
    ),
    drought_simulation_results = list(
      seasonal_breakdown = list(
        drought_months_days       = drought_days,
        drought_months_precip_days = drought_wet_days,
        wet_months_days           = wet_days,
        wet_months_precip_days    = wet_precip_days
      ),
      precipitation_totals = list(
        delta_shifted_total        = round(total_ds_precip, 4),
        drought_delta_shifted_total = round(total_drought_ds_precip, 4),
        mass_balance_difference    = round(mass_balance_ds, 6),
        mass_balance_preserved     = mass_balance_ds <= 0.001
      ),
      scaling_factor_statistics = list(
        drought_months_scaling_factor     = round(mean(spring_factors, na.rm = TRUE), 3),
        wet_months_scaling_factor_min     = if (length(winter_factors) > 0)
                                              round(min(winter_factors, na.rm = TRUE), 3) else NA,
        wet_months_scaling_factor_max     = if (length(winter_factors) > 0)
                                              round(max(winter_factors, na.rm = TRUE), 3) else NA,
        wet_months_scaling_factor_mean    = if (length(winter_factors) > 0)
                                              round(mean(winter_factors, na.rm = TRUE), 3) else NA
      )
    ),
    drought_scaling_factors_by_year = scaling_by_year
  )
  
  json_file <- "dailyWeatherScenario.json"
  write_json(metadata, json_file, pretty = TRUE, auto_unbox = TRUE)
  cat("Metadata JSON saved to:", json_file, "\n")
  
  return(output_data)
}

# ===================================================================
# Example usage
# ===================================================================
# Equivalent to the original hardcoded behaviour (months 3-8 drought,
# Jan/Feb attributed to previous season-year):
#
#   result <- drought_simulation_with_shifts()
#
# With custom season file and drought factor:
#
#   result <- drought_simulation_with_shifts(
#     input_file    = "short.csv",
#     output_file   = "dailyWeatherScenario.csv",
#     delta_file    = "MonthlyDeltaShifts.csv",
#     season_file   = "droughtSeasons.csv",
#     drought_factor = 0.75
#   )
# ===================================================================

cat("=== DROUGHT SIMULATION WITH DELTA SHIFTS FUNCTION LOADED ===\n")
cat("To use: result <- drought_simulation_with_shifts()\n")
cat("Or with custom parameters:\n")
cat("result <- drought_simulation_with_shifts(\n")
cat("  input_file = 'short.csv',\n")
cat("  output_file = 'dailyWeatherScenario.csv',\n")
cat("  delta_file = 'MonthlyDeltaShifts.csv',\n")
cat("  season_file = 'droughtSeasons.csv',\n")
cat("  drought_factor = 0.75\n")
cat(")\n")
