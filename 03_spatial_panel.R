# spatial panel SAR and SEM

source("R/helpers.R")
suppressPackageStartupMessages({ library(plm); library(splm); library(lmtest) })

out_tab <- "output/tables"
out_fig <- "output/figures"
d <- read.csv("data/food_security_panel_2020_2024_imputed.csv")
raw <- read.csv("data/food_security_panel_2020_2024_raw.csv")

yv <- "y_food_security"
xv <- c("x1_poverty", "x2_jhs_schools", "x3_health_workers",
        "x4_no_electricity", "x5_clean_water")
f <- reformulate(xv, yv)
d <- d |> arrange(district, year)
pd <- pdata.frame(d, index = c("district", "year"))
T_ <- n_distinct(d$year)

# descriptive statistics
say("1. Descriptive statistics")
desc <- raw |>
  pivot_longer(all_of(c(yv, xv)), names_to = "variable") |>
  group_by(variable) |>
  summarise(n_obs = sum(!is.na(value)), mean = mean(value, na.rm = TRUE),
            min = min(value, na.rm = TRUE), max = max(value, na.rm = TRUE),
            sd = sd(value, na.rm = TRUE), cv_pct = 100 * sd / mean,
            skewness = moments::skewness(value, na.rm = TRUE),
            .groups = "drop")
print(desc)
save_table(desc, file.path(out_tab, "T05_descriptive_statistics.csv"))

# food security categories
fs_cat <- function(x) cut(x, c(-Inf, 41.52, 51.42, 59.58, 67.75, 75.68, Inf),
                          labels = c("Very vulnerable", "Vulnerable",
                                     "Somewhat vulnerable", "Somewhat secure",
                                     "Secure", "Very secure"))
cats <- d |> mutate(category = fs_cat(y_food_security)) |>
  count(year, category) |>
  pivot_wider(names_from = year, values_from = n, values_fill = 0)
print(cats)
save_table(cats, file.path(out_tab, "T06_food_security_categories.csv"))

p <- ggplot(d |> mutate(category = fs_cat(y_food_security)),
            aes(lon, lat, colour = category)) +
  geom_point(size = 3) + coord_quickmap() +
  labs(title = "Food security category by district", x = NULL, y = NULL,
       colour = NULL) + theme_paper() +
  scale_colour_manual(values = c("#B2182B", "#EF8A62", "#FDDBC7", "#D1E5F0",
                                 "#67A9CF", "#2166AC"), drop = FALSE) +
  facet_wrap(~year, ncol = 3)
save_plot(p, file.path(out_fig, "F05_food_security_categories.png"), 11, 7)

# spatial weights
say("3. Spatial weights")
co <- district_coords(d)
# real Queen contiguity if a boundary file exists
poly_file <- "data/raw/papua_districts.gpkg"
polys <- NULL
if (file.exists(poly_file)) {
  polys <- st_read(poly_file, quiet = TRUE) |> mutate(district = std_name(district))
  polys <- polys[match(co$district, polys$district), ]
  cat("Queen contiguity from", poly_file, "\n")
} else {
  cat("No polygon file -> Queen approximated by a Delaunay graph (links <= 300 km)\n")
}
# 170 km leaves some districts without neighbours
dist_km <- max(170, ceiling(min_connect_km(co$lon, co$lat)))
cat("Distance band:", dist_km, "km (170 km leaves some districts without",
    "neighbours; the band is widened to the smallest value that connects all)\n")

W <- list(
  Queen = make_weights(co$lon, co$lat, "queen", polygons = polys),
  `2-NN` = make_weights(co$lon, co$lat, "knn", k = 2),
  `3-NN` = make_weights(co$lon, co$lat, "knn", k = 3),
  Distance = make_weights(co$lon, co$lat, "distance", dist_km = dist_km))
w_info <- data.frame(weights = names(W),
                     mean_neighbours = sapply(W, function(w) mean(card(w$neighbours))),
                     min_neighbours = sapply(W, function(w) min(card(w$neighbours))),
                     max_neighbours = sapply(W, function(w) max(card(w$neighbours))))
print(w_info, row.names = FALSE)
save_table(w_info, file.path(out_tab, "T07_weights_summary.csv"))

edges <- bind_rows(lapply(names(W), function(nm) {
  nb <- W[[nm]]$neighbours
  bind_rows(lapply(seq_along(nb), function(i) if (length(nb[[i]]) &&
                                                  nb[[i]][1] != 0)
    data.frame(weights = nm, x = co$lon[i], y = co$lat[i],
               xend = co$lon[nb[[i]]], yend = co$lat[nb[[i]]])))
}))
p <- ggplot() +
  geom_segment(data = edges, aes(x, y, xend = xend, yend = yend),
               colour = "grey55", linewidth = .3) +
  geom_point(data = co, aes(lon, lat), colour = "#C44E52", size = 1.6) +
  facet_wrap(~weights) + coord_quickmap() +
  labs(title = "Spatial networks implied by the four weights matrices",
       x = NULL, y = NULL) + theme_paper()
save_plot(p, file.path(out_fig, "F06_weights_networks.png"), 10, 8)

# global Moran's I per year
say("4. Moran's I of the Food Security Index")
mor <- bind_rows(lapply(names(W), function(nm)
  bind_rows(lapply(sort(unique(d$year)), function(yr) {
    v <- d |> filter(year == yr) |> arrange(district) |> pull(yv)
    cbind(weights = nm, year = yr, moran_row(v, W[[nm]], yv))
  }))))
print(mor[, c("weights", "year", "moran_I", "p_value")], row.names = FALSE)
save_table(mor, file.path(out_tab, "T08_moran_by_year.csv"))
p <- ggplot(mor, aes(year, moran_I, colour = weights)) +
  geom_line() + geom_point(aes(shape = p_value < .05), size = 2.5) +
  scale_shape_manual(values = c(`TRUE` = 16, `FALSE` = 1),
                     labels = c(`TRUE` = "p < 0.05", `FALSE` = "p >= 0.05")) +
  labs(title = "Global Moran's I of the Food Security Index",
       x = NULL, y = "Moran's I", colour = NULL, shape = NULL) + theme_paper()
save_plot(p, file.path(out_fig, "F07_moran_trend.png"), 8, 4.5)

# LM tests
say("5. LM and robust LM tests")
lm_tests <- bind_rows(lapply(names(W), function(nm) {
  bind_rows(lapply(c("pooling", "within"), function(m) {
    s <- sapply(c("lml", "rlml", "lme", "rlme"), function(tt) {
      r <- slmtest(f, data = pd, listw = W[[nm]], test = tt, model = m,
                   effect = "twoways")
      c(stat = as.numeric(r$statistic), p = as.numeric(r$p.value))
    })
    data.frame(weights = nm,
               benchmark = ifelse(m == "pooling", "pooled OLS",
                                  "two-way FE"),
               LM_lag = s["stat", "lml"], p_LM_lag = s["p", "lml"],
               RLM_lag = s["stat", "rlml"], p_RLM_lag = s["p", "rlml"],
               LM_err = s["stat", "lme"], p_LM_err = s["p", "lme"],
               RLM_err = s["stat", "rlme"], p_RLM_err = s["p", "rlme"])
  }))
}))
lm_tests$decision <- with(lm_tests, ifelse(
  p_LM_lag < .05 & p_LM_err >= .05, "SAR",
  ifelse(p_LM_lag >= .05 & p_LM_err < .05, "SEM",
         ifelse(p_LM_lag < .05 & p_LM_err < .05,
                ifelse(p_RLM_lag < .05 & p_RLM_err >= .05, "SAR",
                       ifelse(p_RLM_lag >= .05 & p_RLM_err < .05, "SEM",
                              "SAR & SEM")),
                ifelse(p_RLM_lag < .05 | p_RLM_err < .05,
                       "robust tests only", "no spatial model")))))
print(lm_tests[, c("weights", "benchmark", "LM_lag", "RLM_lag", "LM_err",
                   "RLM_err", "decision")], row.names = FALSE)
save_table(lm_tests, file.path(out_tab, "T09_lm_tests.csv"))

# 24 spatial panel models
say("6. SAR and SEM with three fixed-effects structures x four weights")
fit_spml <- function(type, effect, lw) {
  spml(f, data = pd, listw = lw, model = "within", effect = effect,
       lag = type == "SAR", spatial.error = ifelse(type == "SEM", "b", "none"))
}
y <- pd[[yv]]
rows <- list(); fits <- list()
for (nm in names(W)) for (type in c("SAR", "SEM")) for (eff in
                                                         c("individual", "time", "twoways")) {
  m <- fit_spml(type, eff, W[[nm]])
  ct <- summary(m)$CoefTable
  e <- as.numeric(m$residuals)
  k <- nrow(ct) + 1
  ll <- as.numeric(m$logLik)
  key <- paste(type, eff, nm)
  fits[[key]] <- m
  rows[[key]] <- data.frame(
    model = type, effect = eff, weights = nm,
    term = rownames(ct), estimate = ct[, 1], p_value = ct[, 4],
    logLik = ll, AIC = -2 * ll + 2 * k,
    R2 = 1 - sum(e^2) / sum((y - mean(y))^2),
    R2_spatial = cor(y, y - e)^2)
}
allfits <- bind_rows(rows)
stars <- function(p) ifelse(p < .01, "***", ifelse(p < .05, "**",
                                                   ifelse(p < .1, "*", "")))
wide <- allfits |>
  mutate(cell = sprintf("%.3f%s", estimate, stars(p_value)),
         term = ifelse(term %in% c("lambda", "rho"), "spatial", term)) |>
  select(model, effect, weights, term, cell, AIC, R2, R2_spatial) |>
  pivot_wider(names_from = term, values_from = cell) |>
  relocate(model, weights, effect, all_of(xv), spatial)
print(as.data.frame(wide), row.names = FALSE)
save_table(allfits, file.path(out_tab, "T10_spatial_panel_all_models_long.csv"))
save_table(wide, file.path(out_tab, "T11_spatial_panel_all_models_wide.csv"))

aic_cmp <- allfits |> distinct(model, effect, weights, AIC) |>
  group_by(effect, weights) |>
  summarise(AIC_SAR = AIC[model == "SAR"], AIC_SEM = AIC[model == "SEM"],
            preferred = ifelse(AIC_SAR < AIC_SEM, "SAR", "SEM"),
            .groups = "drop")
print(aic_cmp)
save_table(aic_cmp, file.path(out_tab, "T12_aic_sar_vs_sem.csv"))

# final model: SAR with time fixed effects and Queen weights
say("7. Final model: SAR-TFE, Queen")
final <- fits[["SAR time Queen"]]
print(summary(final))
imp <- impacts(final, listw = W$Queen, time = T_)
imp_tab <- data.frame(variable = xv, direct = imp$res$direct,
                      indirect = imp$res$indirect, total = imp$res$total)
print(imp_tab, row.names = FALSE)
save_table(imp_tab, file.path(out_tab, "T13_final_model_impacts.csv"))

e <- as.numeric(final$residuals)
ks <- ks.test(as.numeric(scale(e)), "pnorm")
bp <- bptest(lm(e^2 ~ ., data = d[, xv]), studentize = TRUE)
res_moran <- bind_rows(lapply(sort(unique(d$year)), function(yr) {
  ee <- e[d$year == yr]
  cbind(year = yr, moran_row(ee, W$Queen, "residual"))
}))
diag_tab <- bind_rows(
  data.frame(test = "Kolmogorov-Smirnov (normality)",
             statistic = unname(ks$statistic), p_value = ks$p.value),
  data.frame(test = "Breusch-Pagan (homoscedasticity)",
             statistic = unname(bp$statistic), p_value = bp$p.value),
  data.frame(test = paste("Moran's I residuals", res_moran$year),
             statistic = res_moran$moran_I, p_value = res_moran$p_value))
print(diag_tab, row.names = FALSE)
save_table(diag_tab, file.path(out_tab, "T14_final_model_diagnostics.csv"))

coef_plot <- allfits |> filter(effect == "time", term %in% xv) |>
  ggplot(aes(estimate, term, colour = weights, shape = model)) +
  geom_vline(xintercept = 0, linetype = 2, colour = "grey60") +
  geom_point(size = 2.6, position = position_dodge(width = .6)) +
  facet_wrap(~term, scales = "free", ncol = 1) +
  labs(title = "Time-fixed-effects coefficients are stable across weights",
       x = "Estimate", y = NULL) + theme_paper() +
  theme(strip.text = element_blank())
save_plot(coef_plot, file.path(out_fig, "F08_coefficients_time_fe.png"), 8, 7)

cat("\nDone. Tables in", out_tab, "| figures in", out_fig, "\n")
