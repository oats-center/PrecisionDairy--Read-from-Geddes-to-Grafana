# Getting started: from zero to a deployed system

This guide walks you step by step from a fresh laptop to the system running on the Geddes cluster. What is finished and what is missing is in **[status.md](status.md)**; read it alongside this guide.

## Step 0: What you need
- A computer with **Linux, macOS, or Windows + WSL**
- **Python 3.11** (the version CI and the container use), **Git**, **make**, and **Podman** (recommended) or Docker
- For deployment (Step 5): an active **Purdue account with access to a Geddes namespace**

## Step 1: Understand the project (about 1 hour)
1. Read the [README](../README.md) and the [reference](reference.md) (how it works, what the pipeline calculates).
2. Skim the paper or the thesis. The paper is ASABE Paper No. 2601200 ([DOI 10.13031/aim.202601200](https://doi.org/10.13031/aim.202601200)); [paper-to-code.md](paper-to-code.md) maps its equations, tables and figures to the code. In the thesis: **Chapter 2** (data flow), **Chapter 3** (herd math), **Chapter 4** (feed math) and **Chapter 5** (containers and dashboards).
3. Read [status.md](status.md) to see the open questions and constraints.

## Step 2: Run everything on your laptop (about 15 minutes, no cluster needed)
```bash
git clone https://github.com/oats-center/PrecisionDairy--Read-from-Geddes-to-Grafana.git
cd PrecisionDairy--Read-from-Geddes-to-Grafana

make help                                      # list all shortcuts

# a) run the tests (no containers needed; Python 3.11, like CI and the container)
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt pytest
make test                                      # expect: 13 passed

# b) start the whole system on made-up data
cp dairy.env.example dairy.env                 # then edit the three passwords
make sample-data
make up                                        # Docker instead of Podman: make up COMPOSE="docker compose"
```
Open **http://localhost:3000** and log in with `GF_SECURITY_ADMIN_USER` / `GF_SECURITY_ADMIN_PASSWORD` from `dairy.env`. The dashboards are in the **Precision Dairy** folder.

> **"No data"?** The sample data covers **20 Nov – 19 Dec 2025**. Set the time picker to those dates, or open
> http://localhost:3000/d/dairy-group-traits?from=2025-11-15&to=2025-12-31

When you are done: `make down` (`make down ARGS=-v` also deletes the test database).

## Step 3: Explore and compare
- Click through the 4 dashboards and compare them with paper **Figures 7–10** (thesis Figures 5.3–5.6).
- To change a dashboard, edit `grafana/build_dashboards.py`, run `make dashboards`, and restart Grafana. **Don't** edit the JSON files by hand.
- Check that every panel still returns data:
  ```bash
  make check-dashboards
  ```

## Step 4: Get access and answers
Work through the [missing information](status.md#2-missing-information-blocking-deployment) in status.md. Start early: access requests take the longest. Write each answer into the matching `REPLACE` spot in `deploy/` (the table says which file).

## Step 5: Try real data, then deploy
1. If you can, copy a few **real** input files (with values anonymized) to your laptop. Put them in a folder with the same layout as `sample_data/` (`afi/`, `allWeights.csv`, `feed-intake/`, `nutrient-table.csv`), set `DATA_DIR=` to that folder in `dairy.env`, and run `make up` again. Fix any column-name problems **now**; it is much easier than on the cluster.
2. Follow **[deploy.md](deploy.md)**:
   - create the secrets
   - load the Grafana configuration
   - apply `deploy/`
   - run the pipeline once by hand
   - open Grafana
3. **Set up feed refusals.** Required before any intake values exist: follow [status.md, "Adding feed refusals"](status.md#adding-feed-refusals).

## Step 6: Keep it running
- **Code change:** push to `main` → GitHub builds a new image tagged `sha-<commit>` → put that tag in `deploy/20-pipeline-cronjob.yaml` → `kubectl apply`.
- **Nutrient table:** the nutritionist must keep it up to date. Ingredients missing from it get no nutrient values.
- **Fresh data depends on people:** the farm-to-cluster upload is manual, so the dashboards are only as current as the last upload. Automating it (StreamCI) is the top future-work item.
