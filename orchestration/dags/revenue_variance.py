"""Demo DAG, not production: deps -> seed -> run -> test on DuckDB with fictional data."""

from pathlib import Path

from airflow.providers.standard.operators.bash import BashOperator
from airflow.sdk import DAG, chain

PROJECT = Path(__file__).resolve().parents[2]
# Same command as the README: dbt gets its own environment, apart from Airflow's dependencies.
DBT = "uvx --with dbt-duckdb --from dbt-core dbt"

with DAG(dag_id="revenue_variance", schedule=None, max_active_runs=1):  # one DuckDB file
    chain(*[
        BashOperator(
            task_id=f"dbt_{step}",
            bash_command=f"{DBT} {step}",
            cwd=str(PROJECT),
            env={"DBT_PROFILES_DIR": str(PROJECT)},
            append_env=True,
        )
        for step in ("deps", "seed", "run", "test")
    ])
