# =============================================================================
# setup.R
# Load packages and create the output folder.
# Run all scripts from the repository root (e.g. via R/run_all.R).
# =============================================================================

suppressMessages({
  library(dplyr)
  library(ggplot2)
  library(tidyverse)
  library(slider)
  library(pROC)
  library(randomForest)
  library(Matrix)
  library(plotly)
  library(purrr)
  library(gbm)
  library(terra)
  library(geodata)
})

dir.create("Figures", showWarnings = FALSE)
