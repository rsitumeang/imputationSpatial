# Data imputation and spatial panel modelling of food security in Papua Island

**Author:** Radian Januari Situmeang, Department of Statistics, Universitas Cenderawasih, Jayapura, Indonesia · [Google Scholar](https://scholar.google.com/citations?hl=en&user=RFzm3UQAAAAJ)

**Paper.** Situmeang, R. J., Titalessy, P. B., Beno, I. S., & Kmuwarak,
R. M. B. (2026). Data imputation and spatial panel modelling of food security
drivers in Papua Island. *CAUCHY – Jurnal Matematika Murni dan Aplikasi*,
11(1). https://doi.org/10.18860/cauchy.v11i1.32446 (revision version)

## Questions

1. Health-worker counts are missing for more than half of the district-years.
   Which imputation method recovers hidden values best: MICE, KNN or
   MissForest?
2. Is food security driven mainly by spillovers between neighbouring
   districts or by each district's own conditions?
3. Which spatial weights matrix and which fixed-effects structure give a
   model that is both well-fitting and interpretable?

## Data

42 districts of Papua Island × 2020–2024 = 210 observations.

| | Variable | Missing |
|---|---|---|
| Y | Food Security Index | 0 |
| X1 | Poverty rate (%) | 0 |
| X2 | Junior high school buildings | 0 |
| X3 | Health workers | **112 (53 %)** |
| X4 | Households without PLN electricity (%) | 1 |
| X5 | Households with clean water (%) | 1 |

## Pipeline

**`R/01_build_data.R`** — builds the incomplete panel and counts missing
values.

**`R/02_imputation.R`** — evaluation by simulated missingness: on the 98
complete rows, hide 15 % of X3, X4 and X5, impute, and compute RMSE and MAE
against the hidden truth; 20 random masks. Year, centroid coordinates and
auxiliary indicators (HDI, LFPR, teachers) are given to every method. The
best method then imputes the real gaps.

**`R/03_spatial_panel.R`**

1. Descriptive statistics and food-security categories by year.
2. Four weights matrices: Queen contiguity, 2-NN, 3-NN, distance band.
3. Global Moran's I per year and weights matrix.
4. LM and robust LM tests (pooled and two-way FE benchmarks).
5. 24 spatial panel models: {SAR, SEM} × {individual, time, two-way FE} ×
   4 weights (`splm::spml`, maximum likelihood). AIC, pseudo-R²,
   spatial R² = corr(y, ŷ)².
6. Final model SAR + time FE + Queen: direct/indirect/total impacts,
   Kolmogorov–Smirnov, Breusch–Pagan and residual Moran's I.

## Results: paper vs re-run

| | Paper | Re-run |
|---|---|---|
| Mean of Y, X1, X2, X5 | 41.21, 26.87, 25.63, 60.01 | **41.21, 26.87, 25.63, 60.01** |
| Best imputation method | MissForest | **MissForest** (then MICE, KNN) |
| "Very vulnerable" districts 2020 → 2024 | 24 → 21 | **24 → 21** |
| "Vulnerable" districts 2020 → 2024 | 7 → 10 | **7 → 10** |
| Moran's I of Y | positive, significant, < 0.4 (Queen) | 0.17–0.25, all p < 0.05 (Queen) |
| LM decision, Queen | SAR & SEM | **SAR & SEM** |
| AIC: SAR vs SEM (time FE, Queen) | 1548 vs 2079 | 1545 vs 2074 |
| SAR-TFE-Queen: poverty | −1.001*** | −0.981*** |
| schools / health workers | 0.236** / 0.005* | 0.174** / 0.007*** |
| no electricity / clean water | −0.209*** / 0.095*** | −0.146*** / 0.090*** |
| spatial lag ρ | 0.128** | 0.122* |
| Two-way FE poverty coefficient | +0.590 (not significant) | +0.584 (not significant) |

Stars: * p < 0.10, ** p < 0.05, *** p < 0.01.

The re-run confirms the paper's main points: imputation by MissForest,
SAR preferred to SEM, coefficients stable across weights under time fixed
effects, and the two-way model over-absorbing variation (R² > 0.93 but
implausible signs).

Why some numbers differ:

* **Imputation error scale.** The paper reports RMSE 63.7; this design hides
  cells of X3, X4 and X5 on the 98 complete rows and averages 20 masks
  (RMSE 193 for MissForest). The ranking of methods is the point.
* **Queen contiguity.** Without a boundary file, Queen is approximated by a
  Delaunay triangulation of centroids with links longer than 300 km removed.
  Add `data/raw/papua_districts.gpkg` (column `district`) to use real
  polygons.
* **Distance band.** At 170 km two districts have no neighbour, which ML
  estimation cannot handle; the band is widened to 238 km, the smallest value
  that connects every district.

## How to run

Open the `.Rproj` file in RStudio (so the working directory is the repository
root), or use a terminal in the repository root:

```bash
Rscript R/install_packages.R   # once
Rscript run_all.R              # full analysis
```

Tables are written to `output/tables/` and figures to `output/figures/`.
They are already included, so the results can be read without running
anything. Random steps use fixed seeds, so every run gives the same numbers.
Tested with R 4.3.3; package versions are in `sessionInfo.txt`.

## Repository structure

```
R/
  00_clean_data.R        clean the raw Papua Island spreadsheet
  01_build_data.R        build the incomplete 2020–2024 panel
  02_imputation.R        MICE vs KNN vs MissForest, then impute
  03_spatial_panel.R     weights, Moran's I, LM tests, 24 SAR/SEM models
  helpers.R              shared functions
data/
  raw/                   original spreadsheet
  processed/             cleaned panel
  food_security_panel_2020_2024_raw.csv
  food_security_panel_2020_2024_imputed.csv
output/tables, output/figures
```

## Related repositories

* *gwpr-poverty-papua*: GWPR of poverty in Papua Province, 2017–2022
* *mgwr-food-security-papua*: GWR and MGWR of food security in Papua Province, 2023
* *mgwr-poverty-indonesia*: GWR and MGWR of poverty in Indonesia's 38 provinces, 2024
* *spatial-regression-knn-food-security-papua*: SAR, SEM, SDM, SDEM, SAC and SLX with KNN weights, Papua Island 2023

## License

Code: MIT (see `LICENSE`). Data: public statistics from BPS (Statistics
Indonesia) and Badan Pangan Nasional; please cite the original sources.
