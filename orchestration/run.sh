#!/usr/bin/env bash
# Run the demo DAG once with a throwaway Airflow home. Exit 0 = DAG succeeded, non-zero = setup or task failure.
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
export AIRFLOW_HOME="$(mktemp -d)"
trap 'rm -rf "${AIRFLOW_HOME:?}"' EXIT
# Never migrate a database inherited from the caller's shell.
export AIRFLOW__DATABASE__SQL_ALCHEMY_CONN="sqlite:///$AIRFLOW_HOME/airflow.db"
export AIRFLOW__CORE__DAGS_FOLDER="$repo/orchestration/dags"
export AIRFLOW__CORE__LOAD_EXAMPLES=False
airflow() {
  uvx --python 3.12 \
    --constraints https://raw.githubusercontent.com/apache/airflow/constraints-3.4.1/constraints-3.12.txt \
    --from apache-airflow==3.4.1 airflow "$@"
}
airflow db migrate >/dev/null
airflow dags test revenue_variance
