#!/usr/bin/env bash
# Slim CI on DuckDB, end to end.
#
#   1. "Production" builds the whole project into the prod schema and keeps
#      its manifest as state, the way Snowflake keeps the artifacts of the
#      last successful run of a dbt project object.
#   2. A "pull request" changes one staging model.
#   3. CI builds only state:modified+ into the ci schema and defers every
#      unchanged upstream ref() to the prod relations.
#   4. The script asserts exactly which models CI built.
#
# Everything happens in a temporary directory; the repository is not touched.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

export DBT_DUCKDB_PATH="$WORK_DIR/warehouse.duckdb"
export DBT_SEND_ANONYMOUS_USAGE_STATS=false

copy_project () {
    mkdir -p "$1"
    (cd "$REPO_DIR" && tar --exclude ./target --exclude ./logs --exclude ./warehouse.duckdb -cf - .) | (cd "$1" && tar -xf -)
}

echo "==> 1. Production run (target: prod)"
copy_project "$WORK_DIR/main"
cd "$WORK_DIR/main"
dbt seed --target prod --quiet
dbt build --target prod --exclude resource_type:seed --quiet
mkdir -p "$WORK_DIR/state"
cp target/manifest.json "$WORK_DIR/state/manifest.json"
echo "    production manifest saved to state/"

echo "==> 2. Pull request changes stg_payments"
copy_project "$WORK_DIR/pr"
cd "$WORK_DIR/pr"
python3 - <<'PY'
from pathlib import Path
model = Path("models/staging/stg_payments.sql")
sql = model.read_text()
sql = sql.replace(
    "    lower(payment_method) as payment_method,\n",
    "    lower(payment_method) as payment_method,\n"
    "    lower(payment_method) = 'voucher' as is_voucher,\n",
)
model.write_text(sql)
PY

echo "==> 3. CI run: dbt build --target ci --select state:modified+ --defer --state <prod state>"
dbt build --target ci --select state:modified+ --defer --state "$WORK_DIR/state"

echo "==> 4. Checking what CI built"
python3 - "$WORK_DIR/pr/target/run_results.json" "$DBT_DUCKDB_PATH" \
    "$WORK_DIR/pr/target/compiled/shop_analytics/models/marts/fct_orders.sql" <<'PY'
import json
import sys

import duckdb

run_results, db_path, compiled_path = sys.argv[1], sys.argv[2], sys.argv[3]
results = json.load(open(run_results))["results"]
built = sorted(
    r["unique_id"].split(".")[-1]
    for r in results
    if r["unique_id"].startswith("model.") and r["status"] == "success"
)
expected = sorted(["stg_payments", "int_order_payments", "fct_orders", "dim_customers"])
print("    models built by CI:", ", ".join(built))
assert built == expected, f"expected {expected}, got {built}"

failed = [r["unique_id"] for r in results if r["status"] not in ("success", "pass")]
assert not failed, f"failed nodes: {failed}"

con = duckdb.connect(db_path, read_only=True)
ci_relations = sorted(
    row[0]
    for row in con.execute(
        "select table_name from information_schema.tables where table_schema = 'ci'"
    ).fetchall()
)
print("    relations in the ci schema:", ", ".join(ci_relations))
assert ci_relations == expected, f"ci schema holds {ci_relations}"

# Deferral: CI's fct_orders must read the unchanged models from prod and
# the rebuilt payment path from ci. The compiled SQL shows which relation
# each ref() resolved to.
compiled = open(compiled_path).read()
for relation in ('"prod"."stg_orders"', '"prod"."int_order_items_priced"', '"ci"."int_order_payments"'):
    assert relation in compiled, f"fct_orders does not read {relation}"
print("    fct_orders in CI reads:")
for line in compiled.splitlines():
    if '"warehouse".' in line:
        print("      " + line.strip())

column = con.execute(
    "select count(*) from information_schema.columns "
    "where table_schema = 'ci' and table_name = 'stg_payments' and column_name = 'is_voucher'"
).fetchone()[0]
assert column == 1, "the PR change is missing from ci.stg_payments"
print("    OK: only the changed model and its children were built; everything else was deferred to prod.")
PY
