# food security panel Papua Island 2020-2024

source("R/helpers.R")

panel <- read.csv("data/processed/papua_island_panel_2017_2024.csv")

d <- panel |>
  filter(year >= 2020, year <= 2024) |>
  transmute(district, province_2017, year, lon, lat,
            y_food_security = food_security_index,
            x1_poverty = poverty_pct,
            x2_jhs_schools = jhs_schools,
            x3_health_workers = health_workers,
            x4_no_electricity = no_pln_electricity_pct,
            x5_clean_water = clean_water_pct,
            aux_hdi = hdi, aux_lfpr = lfpr, aux_jhs_teachers = jhs_teachers) |>
  arrange(district, year)

stopifnot(nrow(d) == 210, n_distinct(d$district) == 42)

miss <- d |>
  summarise(across(starts_with(c("y_", "x")), ~ sum(is.na(.x)))) |>
  pivot_longer(everything(), names_to = "variable", values_to = "n_missing") |>
  mutate(n_observed = nrow(d) - n_missing,
         pct_missing = 100 * n_missing / nrow(d))
say("Missing values, 2020-2024")
print(miss)

out_tab <- "output/tables"
out_fig <- "output/figures"
save_table(miss, file.path(out_tab, "T01_missing_values.csv"), 2)

p <- ggplot(miss, aes(reorder(variable, n_missing), n_missing)) +
  geom_col(fill = "#4C72B0") + coord_flip() +
  geom_text(aes(label = n_missing), hjust = -0.2, size = 3.5) +
  labs(title = "Number of missing values per variable (n = 210)",
       x = NULL, y = "Missing cells") + theme_paper()
save_plot(p, file.path(out_fig, "F01_missing_values.png"), 7, 4)

miss_year <- d |> group_by(year) |>
  summarise(across(starts_with("x"), ~ sum(is.na(.x)))) |>
  pivot_longer(-year, names_to = "variable", values_to = "n_missing")
save_table(miss_year, file.path(out_tab, "T02_missing_by_year.csv"))

write.csv(d, "data/food_security_panel_2020_2024_raw.csv",
          row.names = FALSE)
cat("Saved .../data/food_security_panel_2020_2024_raw.csv\n")
