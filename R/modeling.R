# =============================================================================
# modeling.R
# Logistic Regression (baseline) vs. Random Forest vs. GBM, evaluated with
# expanding-window (time-aware) cross-validation on AUC.
# Requires: setup.R, preprocessing.R
# =============================================================================

model_df <- panel_fire %>%
  mutate(y_next = factor(y_next, levels = c(0, 1))) %>%
  select(y_next, lat_bin, lon_bin, state,
         month_cos, month_sin, year,
         n_fires, fire_lag12, fire_roll3, fire_roll12, size_roll3, size_roll12, medlarfire_p3,
         smallfire_p3, elev)

# ---- Expanding-window CV ----------------------------------------------------
# For each fold: train on all years <= t, validate on year t+1 (>= 3 training years).
# Baseline (glm) uses the original predictors; RF and GBM add the NEW
# predictors (medlarfire_p3, smallfire_p3, elev).
set.seed(141)
years_sorted <- sort(unique(model_df$year))
min_train_years <- 3

feat_formula_ori <- y_next ~ lat_bin + lon_bin + state + month_cos + month_sin + year +
  n_fires + fire_lag12 + fire_roll3 + fire_roll12 + size_roll3 + size_roll12

feat_formula_new <- y_next ~ lat_bin + lon_bin + state + month_cos + month_sin + year +
  n_fires + fire_lag12 + fire_roll3 + fire_roll12 + size_roll3 + size_roll12 + medlarfire_p3 +
  smallfire_p3 + elev

fold_results <- tibble(
    train_end_year = years_sorted[(min_train_years):(length(years_sorted) - 2)],
    valid_year = years_sorted[(min_train_years + 1):(length(years_sorted) - 1)]) %>%
  mutate(auc_glm = map2_dbl(train_end_year, valid_year, function(tr_end, va_year) {
    train <- model_df %>% filter(year <= tr_end)
    valid <- model_df %>% filter(year == va_year)
    fit <- glm(feat_formula_ori, data = train, family = binomial)
    p_hat <- predict(fit, newdata = valid, type = "response")
    roc_obj <- roc(response = valid$y_next, predictor = p_hat, quiet = TRUE)
    as.numeric(auc(roc_obj))}),

    auc_rf = map2_dbl(train_end_year, valid_year, function(tr_end, va_year) {
      train <- model_df %>% filter(year <= tr_end) %>%
        mutate(y_next = factor(y_next, levels = c(0, 1)))
      valid <- model_df %>% filter(year == va_year) %>%
        mutate(y_next = factor(y_next, levels = c(0, 1)))
      rf_fit <- randomForest(feat_formula_new, data = train, ntree = 500, mtry = 4)
      p_hat <- predict(rf_fit, newdata = valid, type = "prob")[, "1"]
      roc_obj <- roc(response = valid$y_next, predictor = p_hat, quiet = TRUE)
      as.numeric(auc(roc_obj)) }),

    auc_gbm = map2_dbl(train_end_year, valid_year, function(tr_end, va_year) {
      train <- model_df %>% filter(year <= tr_end) %>%
        mutate(y_next = as.numeric(as.character(y_next)))
      valid <- model_df %>% filter(year == va_year) %>%
        mutate(y_next = as.numeric(as.character(y_next)))
      gbm_fit <- gbm(
        formula = feat_formula_new,
        data = train,
        distribution = "bernoulli",
        n.trees = 400,
        interaction.depth = 3,
        shrinkage = 0.02,
        n.minobsinnode = 10,
        bag.fraction = 0.8,
        verbose = FALSE
        )
      p_hat <- predict(gbm_fit, newdata = valid, n.trees = 400, type = "response")
      roc_obj <- roc(response = valid$y_next, predictor = p_hat, quiet = TRUE)
      as.numeric(auc(roc_obj))
      })
    )
print(fold_results)

# ---- AUC by validation year -------------------------------------------------
fold_long <- fold_results %>%
  pivot_longer(
    cols = c(auc_glm, auc_gbm, auc_rf),
    names_to = "model",
    values_to = "auc"
  )

p_auc <- ggplot(fold_long, aes(x = valid_year, y = auc, color = model)) +
  geom_line(linewidth = 1) +
  geom_point(size = 2) +
  labs(
    title = "Time-aware cross-validation diagnostic: AUC by validation year",
    x = "Validation year",
    y = "AUC",
    color = "Model"
  ) +
  theme_minimal()
print(p_auc)
ggsave("Figures/cv_auc_by_year.png", p_auc, width = 8, height = 4.5, dpi = 200)

# ---- Relative improvement over the baseline --------------------------------
cat('Overall, GBM outperforms logistic regression in AUC by ',
    round(mean(fold_results$auc_gbm) / mean(fold_results$auc_glm) * 100, 2) - 100, "%", sep = '')
cat('\nOverall, Random Forest outperforms logistic regression in AUC by ',
    round(mean(fold_results$auc_rf) / mean(fold_results$auc_glm) * 100, 2) - 100, "%\n", sep = '')
print(colMeans(fold_results[, c("auc_glm", "auc_rf", "auc_gbm")]))

# ---- Final GBM on all data: variable importance ----------------------------
set.seed(141)
gbm_final <- gbm(
  formula = feat_formula_new,
  data = model_df %>% mutate(y_next = as.numeric(as.character(y_next))),
  distribution = "bernoulli",
  n.trees = 400,
  interaction.depth = 3,
  shrinkage = 0.02,
  n.minobsinnode = 10,
  bag.fraction = 0.8,
  verbose = FALSE
)
print(summary(gbm_final, method = relative.influence, cBars = 10, las = 2))

png("Figures/gbm_variable_importance.png", width = 1600, height = 1000, res = 200)
par(mar = c(5, 9, 2, 2))  # wider left margin so variable names are not cut off
summary(gbm_final, method = relative.influence, cBars = 10, las = 2, plotit = TRUE)
dev.off()
