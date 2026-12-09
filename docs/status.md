# Status: what is done, what is missing, and why

This document is for the next person who picks up the project. The original author could not finish the deployment because their Purdue account access became limited. Everything that does **not** need the cluster is done and tested. What remains needs someone with **active Geddes access** and a few answers from **RCAC / Purdue IT**.

This is the only place where status, missing items and the feed-refusals setup are described; other documents link here. Step-by-step guide: [getting-started.md](getting-started.md).

---

## 1. Status

| Part | Status |
|---|---|
| Milk yield pipeline (`milk_yield_pipeline.py`) | ✅ works on synthetic data; matches the thesis statistics (80 % t CI, n ≥ 2) |
| Feed intake pipeline (`feed_intake_pipeline.py`) | ✅ works; reproduces paper Tables 6 and 7 (thesis Tables 4.3/4.4) (e.g. DRYCOW 2025-12-16: 1708 vs 1684 lb DM → 1.43 %) |
| PostgreSQL loader | ✅ stable table names, snake_case columns; tested with Podman against PostgreSQL 16, including the read-only Grafana user (can read, cannot write) |
| Container image | ✅ builds with Podman 5.7 and runs the full workflow as non-root (exit 0). CI will also build it and push it to GHCR. |
| Grafana dashboards | ⚠️ **reconstructed** from the thesis text (the originals were never exported). All 4 load in Grafana 11.6 and all 12 panels return data through Grafana (`tests/check_grafana_panels.py`), but the visual layout has not been compared with paper Figures 7–10 (thesis Figures 5.3–5.6). |
| Kubernetes manifests | ⚠️ written, **never applied**: placeholders still need values (see §2) |
| Deployed on Geddes | ❌ not done |
| Real data | ❌ never run in this repo. Tested only on synthetic data that follows the thesis tables. |

## 2. Missing information (blocking deployment)

Every `REPLACE` in `deploy/` corresponds to one of these.

| # | Missing | Where it goes | Who can answer |
|---|---|---|---|
| 0 | **Cluster access** for the person deploying. Rancher, `kubectl` and the image registry all use your Purdue account. **This is the biggest obstacle** (see §3). | — | your advisor → RCAC |
| 1 | **How pods can read the PASDE Data Depot** (`/depot/agpasde/...`): an existing PVC in the namespace? a hostPath? something else? | `deploy/20-pipeline-cronjob.yaml`, volume `pasde` | RCAC |
| 2 | **Real path of the PCDart body-weight file** (`allWeights.csv`). It may be a manual export, not something PASDE delivers. | `CH3_WEIGHTS_CSV` | PASDE team / lab |
| 3 | **Real path of the TMR Tracker files** | `CH4_FEED_INTAKE_DIR` | PASDE team |
| 4 | **Real path of the nutrient table.** The nutritionist keeps it as Excel with macros on the farm computer, so a CSV (or the xlsx) must reach the Depot. | `CH4_NUTRIENT_TABLE` | nutritionist / farm |
| 5 | Namespace name, Ceph **storage class** names, resource quota | all `storageClassName`, `kubectl` context | visible in Rancher once logged in |
| 6 | **Ingress** class and host name for Grafana. Should farm staff reach it off campus? | `deploy/30-grafana.yaml` | RCAC |
| 7 | **Real path and column header of the feed refusals (weighbacks)**. Does not block deployment, but no intake values exist until it is set. | `CH4_REFUSALS_PATH`, `CH4_REFUSALS_COLUMN` (see ["Adding feed refusals"](#adding-feed-refusals)) | PASDE team / farm |
| 8 | Real column names of the input files. The code recognizes many variants, but real files were never tested here. | none, unless a run fails | first real run |

The only path known for sure is Afimilk: `/depot/agpasde/data/Reference/purdue/asrec/dairy/afimilk-daily`.

## 2b. Work not yet in this repo (private server)
Part of the original work lives on a separate private Fedora server and will be added later:
- `migrar.py`, the script that converts data into SQL
- several versions of the database
- the Grafana setup used there

When it is added, compare its dashboards and SQL with `grafana/` here. Prefer the originals where they differ, and remove any passwords before committing; this repo is public.

## 3. Constraints

### Access and IT (the biggest obstacle)
- **Geddes access is per person.** Rancher, `kubectl` and Harbor all use the Purdue career account. A limited or expired account cannot deploy. Make sure the next maintainer has an active account **in the right namespace** before starting. The lab PI may need to request it from RCAC.
- IT said namespace owners can deploy and manage workloads **themselves**, so IT does not need to deploy it. They are still the source for the facts in §2.
- **Harbor** (`geddes-registry.rcac.purdue.edu`) is only reachable **on campus or via the Purdue VPN** and is optional. CI therefore publishes to **GHCR**, which works from anywhere. GitHub's runners cannot reach Harbor.
- **RCAC rule:** pull Docker Hub images through `geddes-registry.rcac.purdue.edu/docker-hub-cache/...` because of Docker Hub rate limits. The manifests do this already.
- Do not hard-code `/depot/...` in Python. Paths are given only through mounts and env vars.

### Data
- **Upstream ingestion is manual.** Someone must run the Globus upload from the farm computer, and TMR Tracker data reaches that computer by **USB, about weekly**. The dashboards can only be as fresh as the last upload. StreamCI was being evaluated to automate this (thesis §5.2).
- The **nutrient table must be kept current** by the nutritionist. An ingredient missing from the table gets blank nutrient values, and the pipeline does not drop or guess them.
- New ingredient names that do not match the built-in rules can be mapped with an `--ingredient-map` file (`CH4_INGREDIENT_MAP`) instead of changing the code.
- No outlier removal and no filling of missing values: unusual values in the dashboards should be checked in the source system.
- Feed refusals (weighbacks) are wired in but **not configured** (see "Adding feed refusals"). Until they are, the `intake` column is blank and the feeding dashboard measures **delivery accuracy, not intake**.

### Adding feed refusals
> **Untested.** The refusals/intake calculation was added at the supervisor's request after the thesis; it is not covered by tests and has never been run on real refusals data.

The Chapter 4 pipeline computes, per feeding date and recipe (and pen with `--group-by-pen`):

```
intake = dry_actual_weight_sum - refusals
```

The result is two new columns, `refusals` and `intake`, in `error_by_weight.csv` / `chapter4_error_by_weight`. No other calculation changes.

**What the refusals file must contain** (one row per feeding date, recipe and pen; several rows for the same group are added together):

| Content | Header | Notes |
|---|---|---|
| Feeding date | any name the feed-intake files accept (`Feeding Date`, `Date`, ...) | |
| Recipe | same as feed intake (`Recipe Display Name`, `Recipe`, ...) | must be spelled like the TMR Tracker recipe |
| Pen | same as feed intake (`Pen Name`, `Pen`, ...) | required |
| Refused weight | **unknown: this is what you set** | **dry matter**, same unit as Dry Actual Weight |

**Steps**

1. Find the refusals export and note its location and the exact header of the refused-weight column.
2. Check that it is dry matter. If it is as-fed, it must be converted before it is used; the code assumes dry matter.
3. Make sure the file has feeding date, recipe and pen columns, spelled like the TMR Tracker files.
4. Give the pipeline the two values, by one of these ways:
   - **Kubernetes:** uncomment `CH4_REFUSALS_PATH` and `CH4_REFUSALS_COLUMN` in `deploy/20-pipeline-cronjob.yaml`, set them, then `kubectl apply`.
   - **Laptop (`make up`):** mount the file in `compose.yaml` (e.g. `- ${DATA_DIR:-./sample_data}/refusals:/data/refusals:ro,Z` under the pipeline's `volumes`) and set `CH4_REFUSALS_PATH=/data/refusals` and `CH4_REFUSALS_COLUMN=<header>` in `dairy.env`.
   - **Container / `run_all.py`:** set the env vars `CH4_REFUSALS_PATH` and `CH4_REFUSALS_COLUMN`.
   - **Directly:** `python src/feed_intake_pipeline.py --refusals-path <path> --refusals-column "<header>" ...`
   - **Permanent default:** set `DEFAULT_REFUSALS_PATH` and `DEFAULT_REFUSALS_COLUMN` at the top of `src/feed_intake_pipeline.py`.
5. Run it and read the log:
   - `Refusals column mapping: ...` shows which columns were used.
   - `... formula/day group(s) have no refusals record` means those days get blank intake.
   - `... refusals group(s) match no feed-intake formula` usually means recipe or pen names are spelled differently in the two files.
6. If the date, recipe or pen headers are not recognized, add the real header to `FEED_COLUMN_CANDIDATES` in `src/feed_intake_pipeline.py`.

### Security
- No farm data, outputs or passwords in git or in the image (`.gitignore` and `.containerignore` enforce this).
- Grafana connects with a **read-only** database user.
- Grafana should not be public with anonymous access turned on.

## 4. Suggested order for the next person
1. Run it locally: `make test`, then `make up` (see [getting-started.md](getting-started.md), Step 2). This takes about 15 minutes and needs no cluster.
2. Get Geddes access and answers to §2 items 1–5.
3. If possible, copy a few **real** input files (with values anonymized) and run the pipeline locally against them. Fix any column-name mismatches **before** deploying.
   - **Check the ingredient codes.** The original code coded "SOYBEAN MEAL" as `SOY` (soy hulls); see §5. List every ingredient name in the real TMR files with the code the pipeline gives it:
     ```bash
     python3 -c "
     import sys; sys.path.insert(0, 'src')
     from feed_intake_pipeline import load_feed_intake_data, find_column, FEED_COLUMN_CANDIDATES, standardize_ingredient_code
     df = load_feed_intake_data(sys.argv[1])
     col = find_column(df, FEED_COLUMN_CANDIDATES['ingredient_name'])
     for name in sorted(df[col].dropna().astype(str).unique()): print(repr(name), '->', standardize_ingredient_code(name))
     " <path to the TMR files>
     ```
     Every code must match a code in the nutrient table. Watch soy products: a name the rules do not know (e.g. `SOYPLUS`, `SOYBEANS`) falls back to its first three letters and gets **soy-hull** values. Fix wrong codes with an `--ingredient-map` file (`CH4_INGREDIENT_MAP`), not by editing the code.
     If any name starts with "SOYBEAN", results made with the original code (or the thesis Appendix A.2 code) gave soybean meal soy-hull nutrient values, and the nutrient errors and the soybean meal / soy hull shares from that code should be recalculated.
4. Follow [deploy.md](deploy.md) step by step, starting with a manual Job run.
5. Compare the dashboards with paper Figures 7–10 (thesis Figures 5.3–5.6) and adjust `grafana/build_dashboards.py`.
6. Optional, if the old cluster Grafana still exists: export its dashboards (*Share → Export → Save to file*) and compare.

## 5. Changes from the original repository
The first commit is the original code, unchanged (from `PrecisionDairy--Read-from-Geddes-to-Grafana` @ `cb0a4b7`). Fixes since then:
- The milk yield script (now `milk_yield_pipeline.py`) **did not run** (SyntaxError): a find-and-replace had pasted the end of the script inside `Path("")`. It was repaired; the pasted copy and the remaining copy were identical apart from defaults.
- `run_all.py` passed `--confidence-level`, which Chapter 3 does not accept, so the whole run would fail.
- Chapter 4 coded **"SOYBEAN MEAL" as `SOY`** (soy hulls) instead of `SBM`, because the 3-letter rule ran before the phrase rules. If the real TMR files use the full name, soybean meal got soy-hull nutrient values.
- The PostgreSQL table names did not match the README. They are now fixed explicitly in the loader.
- The Containerfile copied a deleted `watcher.py`, never copied the pipeline, used Python 3.14 (the thesis says 3.11) and ran as root.

Resolved differences from the thesis:
- The monthly body-weight table (`chapter3_weight_group`) now has `T Value`, `CI Lower` and `CI Upper`, as in paper Table 3 (thesis Table 3.5). It uses the same confidence level as milk yield (`--confidence`, default 80 %) and is only computed when a group has at least 2 cows that month.

Known differences from the thesis, left as-is:
- The nutrient table's NDF column is stored as `andfom` (the lab's aNDFom). The dashboards label it NDF.
- **Ingredients missing from the nutrient table.** The paper says these ingredients are excluded. The code does not exclude them: `calculate_nutrient_error_by_formula` divides nutrient totals by the **full** batch dry-matter weight, including ingredients with no nutrient row. Those ingredients add weight but no nutrients, so the formula's protein, NDF and starch % DM come out lower than they should. The math was left unchanged. Instead:
  - `chapter4_nutrient_error_by_formula` has a column `missing_nutrient_dm_pct`: the share of the batch's actual dry matter with no nutrient data. If it is 0, the numbers are exact. If it is above 0, treat that row's nutrient % DM with caution.
  - The pipeline logs a warning listing every recipe/date pair (and pen, with `--group-by-pen`) where it is above 0, with the percentage.
  - The fix is to add the missing ingredients to the nutrient table (see the ingredient-code check above), not to change the code.
- The paper text says DIM has an 80% CI; the code (and paper Table 1) report mean DIM only.
