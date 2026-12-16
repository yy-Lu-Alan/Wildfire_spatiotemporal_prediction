# Wildfire Occurrence Prediction: Next-Month Forecasting on a U.S. Grid-Month Panel

This project turns ~100k historical U.S. wildfire records (1992–2015) into a grid × month forecasting panel, engineers time-aware fire-history, seasonal, and elevation features, and compares Logistic Regression, Random Forest, and Gradient Boosting (GBM) under **expanding-window cross-validation** to avoid temporal leakage.

> Final project for **STA 141A (Fundamentals of Statistical Data Science), UC Davis**. Individual project.
> Language: **R**

![Spatial pattern of next-month notable-fire rate](Figures/eda1_spatial_pattern.png)

---

## Highlights

- **Grid-month panel construction:** event-level fire records → a balanced panel of every (grid cell, month) pair, including no-fire months, with a next-month binary target `y_next`. About 99% of observations are negative, so the target is a rare event.
- **Time-aware feature engineering:** 12-month lag, 3- and 12-month rolling fire counts and burned area, cyclical month encoding (sin/cos).
- **New predictors:** indicators for small (< 300 ac) and medium/large (≥ 300 ac) fires in the previous 3 months, and **grid-cell elevation** pulled from SRTM via `geodata`.
- **Leakage-aware evaluation:** expanding-window CV (train on years ≤ *t*, validate on year *t*+1), scored with AUC.
- **Result:** GBM gives the best performance, with a mean AUC **~6.9% higher** than the logistic regression baseline. Random Forest scores ~1.5% below the baseline and varies a lot from year to year.

## Results

| Model | Predictors | Mean CV AUC | vs. baseline |
|---|---|---|---|
| Logistic Regression (baseline) | original 12 | 0.693 | — |
| Random Forest (500 trees, mtry = 4) | original 12 + 3 new | 0.683 | −1.48% |
| **GBM** (400 trees, depth 3, lr = 0.02) | original 12 + 3 new | **0.741** | **+6.9%** |

![AUC by validation year](Figures/cv_auc_by_year.png)

**Variable importance (final GBM):** among the new predictors, elevation is clearly useful (relative influence ≈ 10.5), while the 3-month small and medium/large fire indicators add little (≈ 0.3 and ≈ 0.0). `size_roll12` is much stronger than `size_roll3`, which suggests that long-term fire history carries more signal than the most recent months.

![GBM variable importance](Figures/gbm_variable_importance.png)

## Exploratory analysis

| Seasonality | Elevation |
|---|---|
| ![Seasonality](Figures/eda2_seasonality.png) | ![Elevation](Figures/eda5_elevation.png) |

- There is strong seasonality: risk rises from April and peaks in July. California is well above the rest of the U.S.
- Grid cells with any fire in the previous 3 months have a higher next-month risk, which points to temporal persistence.
- Risk peaks at mid-range elevations, consistent with denser vegetation and forest cover.

## Method

**Unit of analysis.** Each grid cell *g* (1° × 1°, floor-binned) and month *t*. The panel includes every grid cell that ever recorded a notable fire, crossed with every month in the study period.

**Target.** $Y_{g,t} = 1$ if at least one fire ≥ 300 acres occurs in cell *g* in month *t*+1. The 300-acre threshold follows U.S. large-fire reporting conventions for grass/brush fuel models.

**Predictors.**

| Group | Features |
|---|---|
| A. Static | `lat_bin`, `lon_bin`, `state` (majority state in cell) |
| B. Seasonal | `month_sin`, `month_cos`, `year` |
| C. Fire history | `n_fires`, `fire_lag12`, `fire_roll3`, `fire_roll12`, `size_roll3`, `size_roll12`, **`smallfire_p3`**, **`medlarfire_p3`** |
| D. Environment | **`elev`** (SRTM 30″, value at cell center) |

Bold = new predictors added in this project.

**Validation.** Expanding window: for each fold, train on all years ≤ *t* (with at least 3 training years) and validate on year *t*+1. Metric: ROC AUC (`pROC`).

## Repository structure

```
├── README.md
├── R/
│   ├── setup.R           # libraries, output folder
│   ├── preprocessing.R   # grid-month panel + feature engineering
│   ├── eda.R             # exploratory plots
│   ├── modeling.R        # time-aware CV, AUC, variable importance
│   └── run_all.R         # runs the full pipeline
├── Dataset/
│   ├── README.md
│   └── wildfires_sample_100k.csv.gz
├── Figures/              # plots used in this README
└── Report/
    ├── STA141A_Final_Project.Rmd    # original course report (narrative + code)
    └── STA141A_Final_Project.html   # rendered report, open in a browser
```

The scripts in `R/` reproduce the same analysis as the report, split into steps. `Report/` keeps the original submission as-is.

## How to reproduce

```r
# from the repository root, in R / RStudio
install.packages(c("tidyverse", "slider", "pROC", "randomForest", "Matrix",
                   "plotly", "gbm", "terra", "geodata", "maps"))
source("R/run_all.R")
```

The first run downloads the USA elevation raster via `geodata::elevation_30s()` (internet required). The spatial map uses `annotation_borders()`, which requires ggplot2 ≥ 4.0.

To read the full report without running anything, download `Report/STA141A_Final_Project.html` and open it in a browser.

## Limitations and future work

- Tree counts (400–500) were limited by compute, so more trees, tuned hyperparameters, or **XGBoost** may improve the AUC.
- The 3-month fire indicators were weak. Longer windows (1–2 years) look more promising, given how strong `size_roll12` is.
- Adding land cover ([MRLC NLCD, 1985–2024](https://www.mrlc.gov/data)), precipitation, and climate covariates would strengthen the environmental features.
- The 1° grid is coarse: some cells extend past the U.S. border, and cell-center elevation is an approximation.

## Data

- Wildfire records: https://www.kaggle.com/datasets/rtatman/188-million-us-wildfires

- Elevation: https://cran.r-project.org/web/packages/geodata/index.html
