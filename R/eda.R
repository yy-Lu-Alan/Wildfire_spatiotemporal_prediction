# =============================================================================
# eda.R
# Exploratory data analysis on panel_fire. Static figures are saved to Figures/.
# Requires: setup.R, preprocessing.R
# =============================================================================

# ---- EDA 1: Spatial pattern -------------------------------------------------
eda_spatial <- panel_fire %>%
  group_by(lat_bin, lon_bin) %>%
  summarise(fire_rate = mean(y_next), .groups = "drop")
p_spatial <- ggplot(eda_spatial, aes(x = lon_bin, y = lat_bin, fill = fire_rate)) +
  coord_quickmap(xlim = c(-125, -65), ylim = c(25, 50)) +
  geom_tile() +
  annotation_borders("state", colour = "orange", fill = NA, linewidth = 0.2) +
  labs(
    title = "Spatial pattern: Mean next-month notable-fire rate by grid cell",
    x = "Longitude bin (floor)",
    y = "Latitude bin (floor)",
    fill = "Probability of next month fire"
  )
print(p_spatial)
ggsave("Figures/eda1_spatial_pattern.png", p_spatial, width = 9, height = 5, dpi = 200)

# ---- EDA 2: Temporal pattern (California vs. other) ------------------------
eda_ca_compare <- panel_fire %>%
  mutate(region = ifelse(state == "CA", "California", "Other")) %>%
  group_by(region, month) %>%
  summarise(mean_y_next = mean(y_next), .groups = "drop")
p_season <- ggplot(eda_ca_compare, aes(x = month, y = mean_y_next, color = region)) +
  geom_line() +
  geom_point() +
  scale_color_manual(values = c("California" = "orange", "Other" = "skyblue")) +
  scale_x_continuous(breaks = 1:12) +
  labs(title = "Seasonality: Mean probability of a notable fire in the next month",
       x = "Month", y = "Probability of next month fire") +
  theme_minimal()
print(p_season)
ggsave("Figures/eda2_seasonality.png", p_season, width = 8, height = 4.5, dpi = 200)

# ---- EDA 3: Fires in the previous three months -----------------------------
eda_recentf <- panel_fire %>%
  group_by(medlarfire_p3) %>%
  summarise(mean_y_next = mean(y_next), .groups = "drop")
p_medlar <- ggplot(eda_recentf, aes(x = factor(medlarfire_p3), y = mean_y_next)) +
  geom_col(fill = "skyblue") +
  geom_text(aes(label = scales::percent(mean_y_next)), vjust = 0.1) +
  labs(title = "Previous three months large or medium fires and next month fire probability",
       x = "Medium or Large fire in previous three months",
       y = "Probability of next month fire") +
  theme_minimal()
print(p_medlar)
ggsave("Figures/eda3a_prev3m_medium_large_fire.png", p_medlar, width = 8, height = 4.5, dpi = 200)

eda_recentf <- panel_fire %>%
  group_by(smallfire_p3) %>%
  summarise(mean_y_next = mean(y_next), .groups = "drop")
p_small <- ggplot(eda_recentf, aes(x = factor(smallfire_p3), y = mean_y_next)) +
  geom_col(fill = "skyblue") +
  geom_text(aes(label = scales::percent(mean_y_next)), vjust = 0.1) +
  labs(title = "Previous three months small fires and next month fire probability",
       x = "Small fire in previous three months",
       y = "Probability of next month fire") +
  theme_minimal()
print(p_small)
ggsave("Figures/eda3b_prev3m_small_fire.png", p_small, width = 8, height = 4.5, dpi = 200)

# ---- EDA 4: Top-6 states by month (interactive, opens in Viewer) -----------
top6_states <- panel_fire %>%
  count(state, sort = T) %>%
  slice_head(n = 6) %>%
  pull(state)
eda_sta_month <- panel_fire %>%
  filter(state %in% top6_states) %>%
  group_by(state, month) %>%
  summarise(mean_y_next = mean(y_next), .groups = "drop")
eda_interative <- eda_sta_month %>%
  plot_ly(x = ~month,
          y = ~mean_y_next,
          text = ~state,
          color = ~state,
          type = "scatter",
          mode = "line",
          hovertemplate = paste("State: %{text}<br>", "Month: %{x}<br>",
                                "Mean y_next: %{y:.4f}", "<extra></extra>")
  ) %>%
  layout(title = "Top6 States mean next month fire probability by month",
         xaxis = list(title = "Month", tickmode = "array", tickvals = 1:12),
         yaxis = list(title = "Probability of fire next month"))
print(eda_interative)

# ---- EDA 5: Elevation -------------------------------------------------------
eda_eve <- panel_fire %>%
  mutate(eve_range = cut(elev, breaks = 5, dig.lab = 6)) %>%
  group_by(eve_range) %>%
  summarise(fire_p = mean(y_next)) %>%
  ggplot(aes(x = eve_range, y = fire_p)) +
  geom_col() +
  coord_flip() +
  theme_minimal() +
  labs(title = "Wildfires Probability in different elevation", x = "Elevation", y = "Probability of fire next month")
print(eda_eve)
ggsave("Figures/eda5_elevation.png", eda_eve, width = 8, height = 4.5, dpi = 200)
