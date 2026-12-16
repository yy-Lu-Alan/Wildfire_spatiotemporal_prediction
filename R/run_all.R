# =============================================================================
# run_all.R
# Reproduce the full pipeline. Run from the repository root:
#   source("R/run_all.R")      # in R / RStudio
#   Rscript R/run_all.R        # in a terminal
# =============================================================================

source("R/setup.R")          # packages, output folder
source("R/preprocessing.R")  # grid-month panel + feature engineering
source("R/eda.R")            # exploratory plots -> Figures/
source("R/modeling.R")       # time-aware CV, AUC, variable importance -> Figures/

cat("\nDone. Figures saved in Figures/.\n")
