# run the full analysis
# usage: Rscript run_all.R

scripts <- c("R/00_clean_data.R",
             "R/01_build_data.R",
             "R/02_imputation.R",
             "R/03_spatial_panel.R")

for (script in scripts) {
  cat("\n>>", script, "\n")
  sys.source(script, envir = new.env(parent = globalenv()))
}

writeLines(capture.output(sessionInfo()), "sessionInfo.txt")
cat("\nDone.\n")
