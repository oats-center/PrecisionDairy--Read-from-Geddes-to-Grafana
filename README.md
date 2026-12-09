# Precision Dairy Dashboards

[![CI](https://github.com/oats-center/PrecisionDairy--Read-from-Geddes-to-Grafana/actions/workflows/ci.yml/badge.svg)](https://github.com/oats-center/PrecisionDairy--Read-from-Geddes-to-Grafana/actions/workflows/ci.yml)

> **Reading the paper alongside the code?** [docs/paper-to-code.md](docs/paper-to-code.md) maps every equation, table and figure of the paper (ASABE Paper No. 2601200) to the function and output table that produces it.

**Taking over this project?** Start here, then follow [docs/getting-started.md](docs/getting-started.md).

This project comes from the MS thesis *Container-Based Data Integration for Centralized Visualization* (Sofia Gerena Godoy, Purdue Agricultural & Biological Engineering, 2026). The results were published as ASABE Paper No. 2601200 ([DOI 10.13031/aim.202601200](https://doi.org/10.13031/aim.202601200)). The thesis and paper explain the *why* and the math; this repository is the *how*. The docs give paper numbers first and thesis numbers in brackets, e.g. "Eq. 6 (thesis Eq. 4.3)".

---

## What this project is

### The problem
The Purdue Dairy farm (ASREC) uses several separate software systems:

| System | What it records |
|---|---|
| **Afimilk** | milk yield per cow per day, days in milk, pen group |
| **PCDart** | herd records, including monthly body weights |
| **TMR Tracker** | feed mixing: how much of each ingredient the nutritionist *called* for and how much was *actually* loaded |
| **Weather sensors** | temperature and humidity inside and outside the barn (shown on a ThingsBoard dashboard run by Purdue IT) |

Their data is copied to Purdue's research computing cluster (**Geddes**), into a shared storage area called the **PASDE Data Depot**. But there it is only usable by researchers with cluster accounts who can write Python. **Farm staff and the nutritionist cannot see it.**

### The solution
An automatic pipeline that, once a day:
1. **reads** the farm files from the Data Depot,
2. **calculates** herd and feeding indicators (milk yield and feed intake; thesis Chapters 3 and 4),
3. **stores** the results in a database, and
4. **shows** them in **Grafana dashboards** that anyone with the link can open in a web browser, with no cluster account needed.

Everything runs in **containers**, packaged software that runs the same way on a laptop and on the cluster. That makes it reproducible and easy to hand over.

### What farm staff get: 4 dashboards
| Dashboard | Choose | See |
|---|---|---|
| **Animal Group Traits** | a pen group + dates | average milk yield (with an 80 % confidence band), average days in milk, number of cows, monthly body weight |
| **Individual Animal Traits** | a cow + dates | that cow's milk yield and body weight across her lactation |
| **Feeding Accuracy** | a recipe + dates | how far each ingredient, each batch, and the ration's protein/fiber/starch were from what the nutritionist planned |
| **Milk Yield, Nutrient Variation & Temperature** | a group, a recipe + dates | milk yield next to feeding errors, plus a link to the weather dashboard |

**Weather is a link, not pipeline data.** Barn and outdoor temperature/humidity stay on the [Purdue IT ThingsBoard weather dashboard](https://things.iot.ag.purdue.edu:8080/dashboard/19c03a10-7aa7-11ef-a5a5-f1b58aedd4e5?publicId=f38b7aa0-980b-11ed-bd32-ed7bfd2cd7b2). The pipeline does not read, store or calculate weather data; the combined dashboard only links to it.

---

## How it works

```
 ┌──────────────── FARM ────────────────┐
 │ Afimilk   PCDart   TMR Tracker  Weather sensors ──► ThingsBoard (Purdue IT)
 └───────────────┬──────────────────────┘
                 │ Globus upload. Today a person starts it by hand; TMR data arrives ~weekly by USB.
                 ▼
 ┌──────────── GEDDES CLUSTER (Kubernetes, managed with Rancher) ────────────┐
 │                                                                            │
 │  PASDE Data Depot  /depot/agpasde/...   (farm files, read-only)            │
 │        │                                                                   │
 │        ▼                                                                   │
 │  ① PIPELINE container  ── runs once a day (Kubernetes CronJob)            │
 │     src/run_all.py                                                         │
 │       a) milk_yield_pipeline.py   → herd tables                            │
 │       b) feed_intake_pipeline.py  → feeding tables                         │
 │       c) load_chapter_outputs_to_postgres.py → database                    │
 │        │                                                                   │
 │        ▼                                                                   │
 │  ② POSTGRESQL database  ── always on, keeps the 14 result tables          │
 │        │  (Grafana uses a read-only login)                                 │
 │        ▼                                                                   │
 │  ③ GRAFANA  ── always on, serves the 4 dashboards                         │
 └────────┬───────────────────────────────────────────────────────────────────┘
          ▼
   Farm staff / nutritionist open a web link
```


Three containers: the **pipeline** (this repo's image) runs once a day and exits; **PostgreSQL** keeps the results; **Grafana** draws the dashboards. Details: [docs/reference.md](docs/reference.md).

---

## What is in each folder

| Folder / file | What is inside |
|---|---|
| `src/` | The pipeline code. `milk_yield_pipeline.py` (milk yield, days in milk, body weight), `feed_intake_pipeline.py` (feeding accuracy, nutrient errors, feed refusals/intake), `run_all.py` (runs both, then loads the database; this is what the container runs), `load_chapter_outputs_to_postgres.py` (loads the output CSVs into PostgreSQL) |
| `tests/` | Automatic tests (`test_pipeline.py`), the synthetic-data generator (`make_sample_data.py`) and the dashboard checks (`check_dashboard_sql.py`, `check_grafana_panels.py`) |
| `grafana/` | The four dashboards. `build_dashboards.py` creates them (edit this, not the JSON); `dashboards/` holds the generated JSON; `provisioning/` tells Grafana where the database and dashboards are |
| `postgres/init/` | Database setup that runs once on first start: creates the `dairy` schema and the read-only user Grafana uses |
| `deploy/` | Kubernetes files for the Geddes cluster: database, daily pipeline job, Grafana. Fill in the `REPLACE` markers first. `templates/` has a password template (never commit real passwords) |
| `docs/` | Documentation: `getting-started.md` (step by step), `status.md` (done, missing, refusals setup), `deploy.md` (cluster deployment), `reference.md` (inputs, outputs, tables, glossary), `paper-to-code.md` (paper equations, tables and figures → code) |
| `docs/data_dictionary/` | Every output column (`1_tables.md`), every formula (`2_formulas.md`) and every math symbol (`3_math_terms.md`) |
| `.github/workflows/` | CI: runs the tests and builds the container image on every pull request and push to `main`; publishes the image for pushes to `main` and version tags |
| `Containerfile` | Recipe for the pipeline container image (Python 3.11) |
| `compose.yaml` | Runs the database, pipeline and Grafana together on your laptop (`make up`) |
| `Makefile` | Shortcuts: `make help` lists them |
| `dairy.env.example` | Template for your settings and passwords; copy it to `dairy.env` (never committed) |
| `requirements.txt` | Python packages the pipeline needs |
| `LICENSE`, `CITATION.cff` | License and how to cite the paper |

`sample_data/` and `outputs/` are created on your computer by `make sample-data` / `make up` and are not in GitHub (`.gitignore`).

---

## Quickstart (about 5 minutes, no cluster needed)

Needs Podman (or Docker), Python 3 and make.

```bash
cp dairy.env.example dairy.env     # then edit the three passwords
python3 -m venv .venv && . .venv/bin/activate && pip install -r requirements.txt
make sample-data                   # synthetic input files in sample_data/
make up                            # PostgreSQL + pipeline + Grafana
```

Open **http://localhost:3000** (login from `dairy.env`); the dashboards are in the **Precision Dairy** folder. The sample data covers 20 Nov – 19 Dec 2025: [open with those dates](http://localhost:3000/d/dairy-group-traits?from=2025-11-15&to=2025-12-31). Stop with `make down`. Tests: `make test`. All shortcuts: `make help`.

---

## Project status

- ✅ The pipeline runs end to end and is tested on **synthetic** data; the full local stack starts with `make up` and every dashboard panel returns data.
- ❌ **Not deployed on the Purdue cluster yet**: cluster access and a few cluster-side facts (mainly where the data lives) are missing.
- ⚠️ **Real farm data has never gone through this code**, and the dashboards are reconstructions that still need comparing with paper Figures 7–10.
- ⚙️ **Feed refusals/intake** is in the code but off and untested until someone configures it.
- 📦 Part of the original work (a SQL conversion script, database versions, Grafana setup) is on a private server and will be added later.

Details, missing items and what to do about each: **[docs/status.md](docs/status.md)**.

---

## Links

| Document | What it is for |
|---|---|
| [docs/getting-started.md](docs/getting-started.md) | step by step, from laptop to cluster |
| [docs/status.md](docs/status.md) | what is done, what is missing, constraints, feed refusals setup, changes from the original code |
| [docs/deploy.md](docs/deploy.md) | detailed deployment on Geddes (Kubernetes) |
| [docs/reference.md](docs/reference.md) | how it works, what is calculated, repository map, inputs and outputs, tables, glossary |
| [docs/paper-to-code.md](docs/paper-to-code.md) | paper equations, tables and figures → code |
| [docs/data_dictionary/](docs/data_dictionary/1_tables.md) | every output column, formula and math symbol |

*Origin: the first commits in this repository are the original scripts (up to `cb0a4b7`). The handover version was developed in [`Sof-ia7/precision-dairy-onboarding-guide`](https://github.com/Sof-ia7/precision-dairy-onboarding-guide) and merged here with its full history; `git log` shows every change.*

---

## How to cite

Gerena-Godoy, S., Buckmaster, D. R., Boerman, J. P., Kalbaugh, K. (2026). *Container-Based Data Integration for Centralized Visualization.* ASABE Paper No. 2601200. DOI [10.13031/aim.202601200](https://doi.org/10.13031/aim.202601200). Machine-readable: [CITATION.cff](CITATION.cff). License: [MIT](LICENSE).
