# Reference

How the system works, what it calculates, where everything is, and a glossary. Status and missing items are in [status.md](status.md).

Table names, CSV folders and settings still use the thesis chapters:
chapter3 / CH3 = milk yield, chapter4 / CH4 = feed intake.

## How it works

**Three containers, three jobs** (see the diagram in the [README](../README.md#how-it-works)):
- **① Pipeline:** this repository's own image, `ghcr.io/oats-center/precisiondairy-pipeline`. It starts, does the math, loads the database and **exits**. It never stores anything itself.
- **② PostgreSQL:** the official database image. It holds the results between runs.
- **③ Grafana:** the official Grafana Open Source image. It reads the database and draws the charts. Its 4 dashboards are stored in this repo as files, so a fresh Grafana always looks the same.

## What the pipeline calculates
Equation and table numbers: [paper-to-code.md](paper-to-code.md). Every column: [data dictionary](data_dictionary/1_tables.md).

- **Milk yield (`milk_yield_pipeline.py`, thesis Ch. 3):** for every group and day, group and month, and cow: mean, standard deviation, standard error and an **80 % confidence interval** (only when there are at least 2 values), for milk yield and monthly body weight. Body weights are matched to cows by month and are **not** invented for missing days.
- **Feed intake (`feed_intake_pipeline.py`, thesis Ch. 4):** everything on a **dry-matter basis**.
  - **Ingredients:** each ingredient's share of the batch (planned vs actual) and its % error.
  - **Batches:** the total batch weight error.
  - **Nutrients:** how those errors change the ration's **crude protein, NDF and starch** (Eq. 4–12 (thesis Eq. 4.1–4.9)).
  - **Feed refusals and intake:** in the code but off until configured; see [status.md](status.md#adding-feed-refusals).
- **Weather:** not processed. The combined dashboard links to the Purdue IT ThingsBoard weather dashboard (`WEATHER_URL` in `grafana/build_dashboards.py`); no weather data goes through this pipeline or the database.
- **Deliberately not done:** filling in missing values, removing outliers, alerts.

## Repository map
What is in each folder and file: see the table in the [README](../README.md#what-is-in-each-folder).

## Container inputs and outputs
| Path inside the container | Contents | Change it with |
|---|---|---|
| `/data/afi` | Afimilk daily `*.parquet` files (the date is taken from the file name if there is no date column) | `CH3_AFI_DIR` |
| `/data/allWeights.csv` | PCDart body weights | `CH3_WEIGHTS_CSV` |
| `/data/feed-intake` | TMR Tracker files (csv, tsv, txt, parquet, xlsx; subfolders included) | `CH4_FEED_INTAKE_DIR` |
| `/data/nutrient-table.csv` | nutrient table (crude protein, NDF, starch as % of dry matter, with dates; the newest row per ingredient is used) | `CH4_NUTRIENT_TABLE` |
| *none by default* | feed refusals; see [status.md](status.md#adding-feed-refusals) | `CH4_REFUSALS_PATH` + `CH4_REFUSALS_COLUMN` |
| `/outputs/chapter3`, `/outputs/chapter4` | CSV copies of every result | `CH3_OUTPUT_DIR`, `CH4_OUTPUT_DIR` |

- **Database settings:** `POSTGRES_HOST`, `POSTGRES_PORT`, `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_SCHEMA`. Without `POSTGRES_HOST`, only the CSVs are written.
- **Handy options:** `python /app/run_all.py --dry-run`, `--skip-chapter3`, `--skip-chapter4`, `--skip-postgres`.
- **Locally** (`compose.yaml`), the host folder with the inputs is `DATA_DIR` in `dairy.env` (default `./sample_data`).

## Database tables (schema `dairy`)
- **Milk yield:** `chapter3_yield_and_dim`, `chapter3_dim_weights_merged`, `chapter3_yield_group_day`, `chapter3_animal_month_yield`, `chapter3_yield_group_month`, `chapter3_cow_month_weight`, `chapter3_weight_group`, `chapter3_yield_per_cow`
- **Feed intake:** `chapter4_filtered_feed_intake`, `chapter4_dry_weight_participation`, `chapter4_weight_difference_ing`, `chapter4_error_by_weight`, `chapter4_nutrient_delivery_by_ingredient`, `chapter4_nutrient_error_by_formula`

The tables are rebuilt on every run. **The dashboards depend on these names**: if you rename one, update `grafana/build_dashboards.py` too, and let the automatic checks confirm it.

## Container image
`ghcr.io/oats-center/precisiondairy-pipeline` (public). Each push to `main` publishes `:latest` and `:sha-<commit>`. **Deploy a `sha-` tag**, so you always know which version is running.

## Glossary
| Term | Meaning |
|---|---|
| **ASREC** | Animal Sciences Research and Education Center, home of the Purdue Dairy unit |
| **PASDE** | the Purdue project and pipeline that collects farm data onto the cluster |
| **Data Depot** | the shared storage on the cluster where PASDE keeps the farm files |
| **Geddes** | Purdue's (RCAC's) Kubernetes cluster where the containers will run |
| **RCAC** | Rosen Center for Advanced Computing: Purdue's research computing group, which runs Geddes |
| **Rancher / kubectl** | the web interface / command-line tool for managing containers on Geddes |
| **Harbor** | Purdue's private image registry (campus/VPN only). Optional here; this project uses GHCR. |
| **GHCR** | GitHub Container Registry, where this repo's image is published |
| **Container / image** | an image is packaged software; a container is a running copy of it |
| **CronJob** | a Kubernetes job that runs on a schedule (here: daily) |
| **Grafana** | open-source dashboard software |
| **DIM** | days in milk: days since the cow calved |
| **TMR** | total mixed ration: the blended feed delivered to each pen |
| **Called / actual weight** | what the recipe asked for / what was really loaded |
| **DM** | dry matter: feed weight without water. All feed math uses it. |
| **CP / NDF** | crude protein / neutral detergent fiber |
| **80 % CI** | 80 % confidence interval: the shaded band around averages |
