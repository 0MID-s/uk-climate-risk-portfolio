# prepare_flows.R
# Builds data/parrett_annual_max.csv, the input file of parametric_engine.R.
#
# Source: Environment Agency Hydrology API, daily mean flow (m3/s), Open Government Licence v3.0
#   https://environment.data.gov.uk/hydrology/doc/reference
# Gauges (the main rivers that reach the Parrett flood plain above Langport):
#   Chiselborough (River Parrett), Ashford Mill (River Isle), Pen Mill (River Yeo)
#
# Index: highest 10-day mean of the three flows added together, per water year (October to September).
# A 10-day mean is used only if all 30 daily values exist. Gaps are not filled.
# Values the Agency flags as Estimated, Suspect or Unchecked are used as published and counted.
#
# Run: Rscript --vanilla prepare_flows.R [folder for the downloaded readings]

folder <- commandArgs(trailingOnly = TRUE)
folder <- if (length(folder)) folder[1] else tempdir()

gauges <- c(
  Chiselborough = "7998bf73-641d-4084-b00c-ca6989f2ba2b",
  AshfordMill   = "404429da-b05c-4c95-98ee-4941b2133cb6",
  PenMill       = "3b5fce31-211e-4999-b7b5-b9fcf1e1ae3d"
)

read_gauge <- function(name) {
  file <- file.path(folder, paste0(name, ".csv"))
  if (!file.exists(file)) {
    download.file(
      paste0("https://environment.data.gov.uk/hydrology/id/measures/", gauges[[name]],
             "-flow-m-86400-m3s-qualified/readings.csv?_limit=200000"),
      file, quiet = TRUE
    )
  }
  readings <- read.csv(file)
  out <- data.frame(date = as.Date(readings$date), flow = as.numeric(readings$value),
                    not_good = readings$quality != "Good")
  stopifnot("One value per day expected" = !anyDuplicated(out$date))
  names(out)[2:3] <- paste0(name, c("", "_not_good"))
  out
}

flows <- Reduce(function(a, b) merge(a, b, by = "date", all = TRUE), lapply(names(gauges), read_gauge))
flows <- merge(data.frame(date = seq(min(flows$date), max(flows$date), by = "day")), flows, all.x = TRUE)
flows$index <- as.numeric(stats::filter(rowSums(flows[names(gauges)]), rep(1 / 10, 10), sides = 1))

flows$not_good <- as.numeric(stats::filter(rowSums(flows[paste0(names(gauges), "_not_good")]), rep(1, 10), sides = 1))

month <- as.integer(format(flows$date, "%m"))
flows$WaterYear <- as.integer(format(flows$date, "%Y")) - (month < 10)   # named after its first year

# Full water years with all three gauges open: 1966/67 to 2025/26
flows <- flows[flows$WaterYear >= 1966 & flows$WaterYear <= 2025 & !is.na(flows$index), ]
annual <- do.call(rbind, lapply(split(flows, flows$WaterYear), function(y) {
  data.frame(WaterYear = y$WaterYear[1], Date = y$date[which.max(y$index)],
             Flow = round(max(y$index), 2), DaysWithIndex = nrow(y),
             ValuesNotGood = round(y$not_good[which.max(y$index)]), Rejected = FALSE)
}))

# Water years with an Environment Agency Recorded Flood Outline over the site
# (records 26385: 2-5 February 1990; 31192: 20-23 November 2012; 31706: 9 January-27 February 2014)
annual$RecordedFlood <- annual$WaterYear %in% c(1989, 2012, 2013)

write.csv(annual, "data/parrett_annual_max.csv", row.names = FALSE)
cat("Wrote", nrow(annual), "water years to data/parrett_annual_max.csv\n")
