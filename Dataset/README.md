# Data

## `wildfires_sample_100k.csv.gz`

A 100,000-record sample of the U.S. Fire Program Analysis fire-occurrence database (FPA FOD), 1992–2015, gzip-compressed (`readr::read_csv()` reads it directly).

- Source: https://www.kaggle.com/datasets/rtatman/188-million-us-wildfires

Columns used in this project:

| Column | Description |
|---|---|
| `FIRE_YEAR` | Calendar year the fire was discovered |
| `DISCOVERY_DOY` | Day of year the fire was discovered |
| `FIRE_SIZE` | Final fire size (acres) |
| `LATITUDE`, `LONGITUDE` | Ignition location (decimal degrees) |
| `STATE` | State in which the fire burned |

## Elevation (downloaded automatically)

`geodata::elevation_30s(country = "USA", path = "Dataset")` downloads a 30 arc-second elevation raster into this folder on the first run. It is git-ignored and not stored in this repo.
