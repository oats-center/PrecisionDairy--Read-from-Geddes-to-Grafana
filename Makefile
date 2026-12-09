# Common tasks. Run `make help` to list them.
# Override the tools if needed, e.g.  make up COMPOSE="docker compose"  or  make test PYTHON=.venv/bin/python
PYTHON  ?= python3
COMPOSE ?= podman compose
ENV_FILE ?= dairy.env

.DEFAULT_GOAL := help
.PHONY: help test sample-data up down dashboards check-dashboards

help: ## List the available targets
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  make %-18s %s\n", $$1, $$2}'

test: ## Run the unit and end-to-end tests on synthetic data (pytest -q)
	$(PYTHON) -m pytest -q

sample-data: ## Create synthetic input files in sample_data/
	$(PYTHON) tests/make_sample_data.py sample_data

up: $(ENV_FILE) ## Build and start PostgreSQL, the pipeline and Grafana (http://localhost:3000)
	$(COMPOSE) --env-file $(ENV_FILE) up --build

down: ## Stop the local stack (add ARGS=-v to also delete the test database)
	$(COMPOSE) --env-file $(ENV_FILE) down $(ARGS)

dashboards: ## Regenerate grafana/dashboards/*.json from grafana/build_dashboards.py
	$(PYTHON) grafana/build_dashboards.py

check-dashboards: $(ENV_FILE) ## Run every dashboard panel query through the running Grafana
	@# Only the Grafana admin login is read from the env file (other values may contain spaces).
	env $$(grep -E '^GF_SECURITY_ADMIN_(USER|PASSWORD)=' $(ENV_FILE) | xargs) $(PYTHON) tests/check_grafana_panels.py

$(ENV_FILE):
	@echo "$(ENV_FILE) not found. Create it first:  cp dairy.env.example $(ENV_FILE)  (then edit the passwords)" && exit 1
