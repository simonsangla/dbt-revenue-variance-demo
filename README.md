# Revenue variance — a dbt demo

Budget vs actual revenue, decomposed into **volume** and **price** effects, built with dbt.
All data is fictional (generated seeds, seed 42). No client data, no client identity.

```
seeds (orders, budget, products, board_figures)
  -> staging: stg_orders, stg_budget, stg_products   (views)
  -> marts:   fct_monthly_revenue, fct_revenue_variance (tables)
```

- `volume_effect = (actual_units - budget_units) * budget_price`
- `price_effect  = actual_revenue - actual_units * budget_price`
- The two sum to `actual_revenue - budget_revenue` by construction, so that identity is not what is tested. The singular tests
  `assert_variance_bridge_reconciles` and `assert_bridge_covers_all_revenue` tie `budget + volume + price` to the completed revenue
  recomputed straight from the orders seed, so a changed refund filter, a revenue formula change or a dropped join fails the build.

## Run it (no credentials)

```
cd dbt-revenue-variance-demo && DBT_PROFILES_DIR=. uvx --with dbt-duckdb --from dbt-core dbt build
```

31 nodes: 4 seeds, 6 models (incl. the `metricflow_time_spine`), 21 data tests, plus 1 semantic model and 1 metric (`revenue`). `dbt docs generate --static && python3 scripts/sanitize_docs.py` produces `site/index.html`
(neutral build path, share tags, favicon, link-back), the docs site deployed on Vercel.

## Orchestration with Airflow (demo, not production)

One DAG, [`orchestration/dags/revenue_variance.py`](orchestration/dags/revenue_variance.py), runs the project on DuckDB with the fictional seeds. It has no schedule and needs no credentials.

```mermaid
flowchart LR
  deps[dbt deps] --> seed[dbt seed] --> run[dbt run] --> test[dbt test]
  test -->|all pass or warn| ok([DAG run succeeds])
  test -->|any error| ko([DAG run fails])
```

```
bash orchestration/run.sh   # needs uv and network; exit code 0 = success, non-zero = setup or task failure
```

Plain `BashOperator` rather than Astronomer Cosmos: four dbt commands need no extra dependency. Cosmos is worth adding when each model should be its own Airflow task.

Two runs are kept (CI does not run Airflow):

- [`green.txt`](orchestration/evidence/green.txt): the DAG succeeds. 21 data tests, 20 pass and 1 warns on purpose (BF03, see Board Figure Lock).
- [`red.txt`](orchestration/evidence/red.txt): with refunds counted as revenue on a throwaway copy, `dbt_test` fails on `assert_variance_bridge_reconciles` and `assert_bridge_covers_all_revenue`, so the DAG run fails.

## Snowflake

The SQL is plain and was only run on DuckDB. `profiles.snowflake.example.yml` is a template that reads credentials
from environment variables; the published build runs on DuckDB.

## Semantic layer and the OSI export

`models/marts/_semantic_models.yml` defines revenue once as a semantic model (`monthly_revenue`) with a simple
`revenue` metric. dbt 1.12 then writes it to `target/osi_document.json` (Apache Ossie / Open Semantic Interchange)
at parse time, so other tools can read the same definition. Before it, that file was written but empty.

## Proofs

[`proofs/`](proofs/) holds one re-runnable check per claim tested against this demo (claim, test, result).
`bash proofs/run_all.sh` runs them; CI runs them on every push. Browse them on the site at `/proofs.html`.

## Demo video

60-second silent walkthrough with captions (fictional data):
lineage graph -> `fct_revenue_variance` -> Pro Plan, January 2026
(total -29.80 = volume +596.00 + price -625.80) -> the reconciliation tests -> the `dbt build` result as recorded then.

- [`demo/dbt-revenue-variance-16x9.mp4`](demo/dbt-revenue-variance-16x9.mp4) (1920x1080)
- [`demo/dbt-revenue-variance-1x1.mp4`](demo/dbt-revenue-variance-1x1.mp4) (1080x1080, social cut)
- [`demo/hero.png`](demo/hero.png), how it was made: [`demo/recording-notes.md`](demo/recording-notes.md)

## Board Figure Lock

The warehouse must reproduce the figures already published to the board.

- `seeds/board_figures.csv` lists the published figures, one row each: period, metric, value, source deck, owner and the question a business user would ask. BF03 is deliberately 3.90 off, to show a gap.
- `tests/assert_board_figures_reconcile.sql` compares the warehouse with each published figure. It warns and never blocks; the figure's owner decides which side is right. Every gap gets a cause.

```bash
dbt build   # DuckDB: reconcile test warns on BF03
```
