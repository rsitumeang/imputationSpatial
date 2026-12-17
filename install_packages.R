# install required packages

pkgs <- c("readxl", "dplyr", "tidyr", "ggplot2", "scales", "moments", "sf", "spdep", "plm", "splm", "lmtest", "mice", "VIM", "missForest")
missing <- setdiff(pkgs, rownames(installed.packages()))
if (length(missing)) install.packages(missing, repos = "https://cloud.r-project.org")
