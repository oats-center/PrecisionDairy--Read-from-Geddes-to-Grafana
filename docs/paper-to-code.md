# Paper-to-code map

Where each numbered item of the published paper is calculated, and which table holds the result.

**Paper:** Gerena-Godoy, S., Buckmaster, D. R., Boerman, J. P., Kalbaugh, K. (2026). *Container-Based Data Integration for Centralized Visualization.* ASABE Paper No. 2601200. DOI [10.13031/aim.202601200](https://doi.org/10.13031/aim.202601200).

The paper numbers its equations 1–12, tables 1–8 and figures 7–10. The MS thesis numbers the same material by chapter (Eq. 3.x and 4.x, Tables 3.x and 4.x, Figures 5.3–5.6). The docs give the paper number first and the thesis number in brackets, e.g. "Eq. 6 (thesis Eq. 4.3)".

Files: `src/milk_yield_pipeline.py` (milk yield, DIM, body weight) and `src/feed_intake_pipeline.py` (feeding accuracy, nutrients, refusals). Output tables are the PostgreSQL names; the CSV names are in the [table dictionary](data_dictionary/1_tables.md).

| Paper item | What it is | File | Function | Output table |
|---|---|---|---|---|
| Eq. 1–3, Table 1 | Daily group milk yield and DIM: mean, SD, SE, 80 % CI (thesis Eq. 3.2–3.6, Table 3.3) | `milk_yield_pipeline.py` | `summarize_yield_group_day` | `chapter3_yield_group_day` |
| Table 2 | Monthly group milk yield: per-cow monthly mean, then group mean with CI (thesis Table 3.4) | `milk_yield_pipeline.py` | `summarize_animal_month_yield`, `summarize_yield_group_month` | `chapter3_yield_group_month` |
| Table 3 | Monthly group body weight with CI (thesis Table 3.5) | `milk_yield_pipeline.py` | `load_weights_csv`, `merge_dim_weights`, `summarize_weight_group` | `chapter3_weight_group` |
| Per-cow summaries | Per-cow mean daily yield with CI (thesis §3.3.5; no paper number) | `milk_yield_pipeline.py` | `summarize_per_cow_daily_yield` | `chapter3_yield_per_cow` |
| Eq. 4, Table 4 | Batch dry-matter weight; filtered feed-intake records (thesis Eq. 4.1, Table 4.1) | `feed_intake_pipeline.py` | `prepare_feed_intake_data` | `chapter4_filtered_feed_intake` |
| Table 5 | Nutrient table: CP, NDF, starch per ingredient (input file, not an output) | `feed_intake_pipeline.py` | `prepare_nutrient_table` | — (input `nutrient-table.csv`) |
| Eq. 5, Table 6 | Ingredient share of the batch, called and actual (thesis Eq. 4.2, Table 4.3) | `feed_intake_pipeline.py` | `prepare_feed_intake_data` (`call_pct_participation`, `actual_pct_participation`) | `chapter4_dry_weight_participation` |
| Eq. 6 | Ingredient weight error, share-based (thesis Eq. 4.3) | `feed_intake_pipeline.py` | `calculate_weight_difference_ing` (`participation_difference_pct`) | `chapter4_weight_difference_ing` |
| Eq. 7, Table 7 | Batch weight error (thesis Eq. 4.4, Table 4.4) | `feed_intake_pipeline.py` | `calculate_error_by_weight` | `chapter4_error_by_weight` |
| Eq. 8–9 | Nutrient delivered by each ingredient, and its error (thesis Eq. 4.5–4.6) | `feed_intake_pipeline.py` | `calculate_nutrient_delivery_by_ingredient` | `chapter4_nutrient_delivery_by_ingredient` |
| Eq. 10–12, Table 8 | Formula nutrient total, concentration (% DM) and error (thesis Eq. 4.7–4.9, Table 4.5) | `feed_intake_pipeline.py` | `calculate_nutrient_error_by_formula` | `chapter4_nutrient_error_by_formula` |
| Figures 7–10 | The four Grafana dashboards: group traits, individual traits, feeding accuracy, combined yield/nutrient/weather (thesis Figures 5.3–5.6) | `grafana/build_dashboards.py` | `group_traits`, `individual_traits`, `feeding_accuracy`, `combined` | reads the tables above |
| *not in the paper* | Feed refusals and intake (`intake = actual batch DM − refusals`). Added after the thesis, untested, off until configured: see [status.md](status.md#adding-feed-refusals) | `feed_intake_pipeline.py` | `load_refusals_data`, `add_intake` | `chapter4_error_by_weight` (`refusals`, `intake`) |

Not in the paper: thesis Tables 3.1 and 3.2 (`chapter3_yield_and_dim`, `chapter3_dim_weights_merged`) are the cleaned daily inputs to the summaries above, and thesis Eq. 3.7–3.10 (monthly and per-cow means) have no separate paper equation.

Each calculation step, with its inputs and outputs, is in the [formula dictionary](data_dictionary/2_formulas.md).
