# clean the Papua Island panel 2017-2024

source("R/helpers.R")

panel <- read_papua_island("data/raw/Data_Pulau_Papua.xlsx")

say("Papua Island panel")
cat("Districts:", n_distinct(panel$district),
    "| Years:", paste(range(panel$year), collapse = "-"),
    "| Rows:", nrow(panel), "\n")
stopifnot(n_distinct(panel$district) == 42, !anyNA(panel$lon))

miss <- panel |>
  summarise(across(-c(district, province_2017, year, lon, lat),
                   ~ mean(is.na(.x)) * 100)) |>
  pivot_longer(everything(), names_to = "variable",
               values_to = "missing_pct") |>
  arrange(desc(missing_pct))
print(miss, n = Inf)

ensure_dir("data/processed")
utils::write.csv(panel, "data/processed/papua_island_panel_2017_2024.csv",
                 row.names = FALSE)
utils::write.csv(district_coords(panel),
                 "data/processed/papua_island_coordinates.csv",
                 row.names = FALSE)
save_table(miss, "data/processed/missing_values_by_variable.csv", 2)
cat("Saved data/processed/papua_island_panel_2017_2024.csv\n")
