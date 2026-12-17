# imputation: MICE, KNN, MissForest

source("R/helpers.R")
suppressPackageStartupMessages({ library(mice); library(VIM); library(missForest) })

out_tab <- "output/tables"
out_fig <- "output/figures"
d <- read.csv("data/food_security_panel_2020_2024_raw.csv")

model_vars <- c("y_food_security", "x1_poverty", "x2_jhs_schools",
                "x3_health_workers", "x4_no_electricity", "x5_clean_water")
aux_vars <- c("year", "lon", "lat", "aux_hdi", "aux_lfpr", "aux_jhs_teachers")
target <- c("x3_health_workers", "x4_no_electricity", "x5_clean_water")
feat <- c(model_vars, aux_vars)

# the three imputation methods
impute_mice <- function(x, seed) {
  m <- mice(x, m = 5, method = "pmm", maxit = 10, seed = seed,
            printFlag = FALSE)
  Reduce(`+`, lapply(1:5, function(i) as.matrix(complete(m, i)))) / 5
}
impute_knn <- function(x, seed) {
  set.seed(seed)
  as.matrix(kNN(x, k = 5, imp_var = FALSE))
}
impute_missforest <- function(x, seed) {
  set.seed(seed)
  as.matrix(missForest(x, ntree = 300, maxiter = 10, verbose = FALSE)$ximp)
}
methods <- list(MICE = impute_mice, KNN = impute_knn,
                MissForest = impute_missforest)

# simulated-missingness evaluation
say("Evaluating imputation methods (20 random masks)")
complete_rows <- d[complete.cases(d[, feat]), feat]
cat("Complete rows used for evaluation:", nrow(complete_rows), "\n")

n_rep <- 20; mask_rate <- 0.15
eval_rows <- list()
for (r in seq_len(n_rep)) {
  set.seed(1000 + r)
  x <- complete_rows
  mask <- matrix(FALSE, nrow(x), ncol(x), dimnames = list(NULL, names(x)))
  for (v in target) mask[sample(nrow(x), round(mask_rate * nrow(x))), v] <- TRUE
  x[mask] <- NA
  for (m in names(methods)) {
    imp <- methods[[m]](x, seed = r)
    for (v in target) {
      i <- mask[, v]
      err <- imp[i, v] - complete_rows[i, v]
      eval_rows[[length(eval_rows) + 1]] <- data.frame(
        rep = r, method = m, variable = v, n = sum(i),
        sse = sum(err^2), sae = sum(abs(err)),
        range = diff(range(complete_rows[[v]])))
    }
  }
}
ev <- bind_rows(eval_rows)

overall <- ev |> group_by(method, rep) |>
  summarise(rmse = sqrt(sum(sse) / sum(n)), mae = sum(sae) / sum(n),
            .groups = "drop") |>
  group_by(method) |>
  summarise(RMSE = mean(rmse), MAE = mean(mae), RMSE_sd = sd(rmse),
            MAE_sd = sd(mae), .groups = "drop") |> arrange(RMSE)
by_var <- ev |> group_by(method, variable) |>
  summarise(RMSE = sqrt(sum(sse) / sum(n)), MAE = sum(sae) / sum(n),
            NRMSE = sqrt(sum(sse) / sum(n)) / first(range), .groups = "drop")
print(overall)
print(by_var)
save_table(overall, file.path(out_tab, "T03_imputation_performance.csv"))
save_table(by_var, file.path(out_tab, "T04_imputation_performance_by_variable.csv"))

p <- overall |> pivot_longer(c(RMSE, MAE), names_to = "metric") |>
  ggplot(aes(method, value, fill = method)) + geom_col(width = .6) +
  geom_text(aes(label = round(value, 2)), vjust = -0.3) +
  facet_wrap(~metric) + guides(fill = "none") +
  labs(title = "Imputation error on hidden values (lower is better)",
       subtitle = "Average over 20 random masks of 15% of X3, X4, X5",
       x = NULL, y = NULL) + theme_paper()
save_plot(p, file.path(out_fig, "F02_imputation_performance.png"), 8, 4.5)

# impute the real missing cells with every method
say("Imputing the real missing cells")
best <- overall$method[1]
cat("Best method:", best, "\n")
full <- lapply(names(methods), function(m) methods[[m]](d[, feat], seed = 2026))
names(full) <- names(methods)

imputed <- d
for (v in model_vars) {
  imputed[[paste0(v, "_was_missing")]] <- is.na(d[[v]])
  imputed[[v]] <- full[[best]][, v]
}
imputed$imputation_method <- best
write.csv(imputed,
          "data/food_security_panel_2020_2024_imputed.csv",
          row.names = FALSE)

sel <- c("Boven Digoel", "Raja Ampat", "Lanny Jaya", "Waropen")
tr <- imputed |> filter(district %in% sel) |>
  mutate(original = d$x3_health_workers[match(paste(district, year),
                                               paste(d$district, d$year))])
p <- ggplot(tr, aes(year)) +
  geom_line(aes(y = x3_health_workers), colour = "#C44E52", linewidth = .9) +
  geom_point(aes(y = x3_health_workers, shape = x3_health_workers_was_missing),
             colour = "#C44E52", size = 2.5) +
  geom_line(aes(y = original), colour = "#4C72B0", linetype = 2,
            linewidth = .9, na.rm = TRUE) +
  facet_wrap(~district, scales = "free_y") +
  scale_shape_manual(values = c(`FALSE` = 16, `TRUE` = 1),
                     labels = c("observed", "imputed")) +
  labs(title = paste("Health workers: original (blue, dashed) vs",
                     best, "result (red)"),
       x = NULL, y = "Health workers", shape = NULL) + theme_paper()
save_plot(p, file.path(out_fig, "F03_health_workers_trends.png"), 9, 6)

dens <- bind_rows(
  data.frame(source = "Original (observed)", value = d$x3_health_workers),
  data.frame(source = paste("After", best), value = imputed$x3_health_workers)) |>
  filter(!is.na(value))
p <- ggplot(dens, aes(value, fill = source)) +
  geom_density(alpha = .45) +
  labs(title = "Distribution of health workers before and after imputation",
       x = "Health workers", y = "Density", fill = NULL) + theme_paper()
save_plot(p, file.path(out_fig, "F04_health_workers_distribution.png"), 8, 4.5)

cat("Saved .../data/food_security_panel_2020_2024_imputed.csv\n")
