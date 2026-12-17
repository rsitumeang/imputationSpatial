# Data sources

## `raw/Data_Pulau_Papua.xlsx`

District panel for Papua Island: 42 regencies/cities, 2017–2024, compiled by
the author from official publications.

| Column in spreadsheet | Name in `processed/` | Source |
|---|---|---|
| % KEMISKINAN | `poverty_pct` | BPS, percentage of poor population |
| KETAHANAN PANGAN | `food_security_index` | Badan Pangan Nasional, Indeks Ketahanan Pangan (IKP) |
| IPM | `hdi` | BPS, Human Development Index |
| RLS | `mean_years_schooling` | BPS |
| JUMLAH SEKOLAH SMP KEMENDIKBUD | `jhs_schools` | Ministry of Education (Dapodik) |
| JUMLAH GURU SMP KEMENDIKBUD | `jhs_teachers` | Ministry of Education (Dapodik) |
| JUMLAH NAKES | `health_workers` | BPS / Ministry of Health |
| % AIR BERSIH | `clean_water_pct` | BPS |
| LISTRIK | `no_pln_electricity_pct` | Badan Pangan Nasional (FSVA indicator: households without PLN electricity) |
| TPAK | `lfpr` | BPS, labour force participation rate |
| Akses Sanitasi Layak | `sanitation_pct` | BPS |
| GINI RASIO | `gini` | BPS |
| sheet `longlat` | `lon`, `lat` | district centroids |

Other columns are kept in the processed file but are not used.

### Cleaning (in `R/helpers.R`, function `read_papua_island()`)

* Decimal commas and stray characters are converted: `46,19` → 46.19,
  `65.65.` → 65.65.
* `-` and `W` are treated as missing.
* Two obvious typing errors are corrected:
  * Mappi 2023 sanitation `3730` → 37.30
  * Mamberamo Tengah 2021 life expectancy (UHH) `668.4` → 68.4 (between 68.18 in 2020 and 68.81 in 2022)
* District names are standardised to title case so the sheets can be joined.
* `province_2017` marks the 13 districts of West Papua province (before the
  2022 division); the other 29 are the old Papua province.
