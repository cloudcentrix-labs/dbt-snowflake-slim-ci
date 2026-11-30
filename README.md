# dbt Slim CI, from a laptop to dbt Projects on Snowflake

A small, tested dbt project that shows Slim CI working end to end on DuckDB, plus a ready-to-adapt GitHub Actions template for running the same pattern with dbt Projects on Snowflake.

## What this shows

- A layered dbt project (sources, staging, intermediate, marts) with schema tests, singular data tests, a unit test and docs blocks.
- Slim CI that you can watch work: production builds everything, a pull request changes one model, and CI builds only that model and its children while every unchanged `ref()` resolves to production.
- SQL kept portable between DuckDB and Snowflake, so the same project runs locally and in a dbt project object.
- A Snowflake CI template that imports the last successful production run as state with `SYSTEM$DBT_GET_LAST_SUCCESSFUL_RUN_TARGET`, instead of shipping `manifest.json` through an artifact store.

## Read the article

[Slim CI for dbt Projects on Snowflake, without an artifact store](https://cloudcentrix.co.za/blog/snowflake-dbt-projects-slim-ci)

## Quick start

You need Python 3.10 or later and `make`. No Snowflake account is needed for any of this.

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

make build     # load the seeds, then build and test every model on DuckDB
make slim-ci   # production run, pull request change, Slim CI build, assertions
```

`make slim-ci` works in a temporary directory and leaves your checkout untouched. Its last lines look like this:

```text
==> 4. Checking what CI built
    models built by CI: dim_customers, fct_orders, int_order_payments, stg_payments
    relations in the ci schema: dim_customers, fct_orders, int_order_payments, stg_payments
    fct_orders in CI reads:
      from "warehouse"."prod"."int_order_items_priced"
      from "warehouse"."prod"."stg_orders" as orders
      left join "warehouse"."ci"."int_order_payments" as payments
    OK: only the changed model and its children were built; everything else was deferred to prod.
```

The pull request changed `stg_payments`. CI rebuilt it and the three models downstream of it, and `fct_orders` in the CI schema reads its untouched inputs straight from production. That is `--defer` at work.

## How the local demo maps to Snowflake

| Step | Local (DuckDB) | dbt Projects on Snowflake |
|---|---|---|
| Production artifacts | `target/manifest.json` copied to a state folder | Kept by Snowflake for each run of the production dbt project object |
| Getting them into CI | `--state <folder>` | `--import "SYSTEM$DBT_GET_LAST_SUCCESSFUL_RUN_TARGET('<project>') AS 'state'"`, then `--state ./imports/state` |
| CI build | `dbt build --target ci --select state:modified+ --defer --state <folder>` | `snow dbt execute ... build --target ci --state ./imports/state --defer --select state:modified+` |
| Isolation | `prod` and `ci` schemas in one DuckDB file | Production and CI schemas in one Snowflake database |

## Running it on Snowflake

The template in [`snowflake/github-actions-slim-ci.yml`](snowflake/github-actions-slim-ci.yml) deploys each pull request as a tester dbt project object and runs the Slim CI build against the last successful production run. To use it:

1. Copy the template to `.github/workflows/` in your repository and replace the placeholders in its `env` block.
2. Create a Snowflake service user with a GitHub OIDC workload identity, as described in the [snowflake-actions README](https://github.com/snowflakedb/snowflake-actions), and store your account identifier in the `SNOWFLAKE_ACCOUNT` secret.
3. Run [`snowflake/setup.sql`](snowflake/setup.sql) to grant the CI role `MONITOR` on the production project.
4. Edit [`dbt_projects_profiles.yml`](dbt_projects_profiles.yml) with your role, warehouse and database. Snowflake reads this file in place of `profiles.yml`; the local dbt CLI ignores it.
5. Make sure the production project has a successful run in the last 14 days. Older runs are not importable as state.

Two things the template does not handle for you:

- **Parallel pull requests.** Every pull request deploys to the same tester object and builds into the same CI schema. Writeback is off, but relations can still collide. For one database per pull request, see Snowflake's [per-PR CI/CD tutorial](https://docs.snowflake.com/en/user-guide/tutorials/dbt-projects-on-snowflake-advanced-ci-cd-tutorial).
- **The live-version requirement.** Slim CI needs dbt project objects that use a single mutable live version. Older versioned objects must be migrated first; see the [Slim CI documentation](https://docs.snowflake.com/en/user-guide/data-engineering/dbt-projects-on-snowflake-slim-ci-defer-to-prod).

## Repository layout

```text
.
├── dbt_project.yml              project config; seeds land in a shared raw schema
├── profiles.yml                 DuckDB profile with prod and ci targets (local and CI)
├── dbt_projects_profiles.yml    Snowflake profile, read only by dbt Projects on Snowflake
├── macros/
│   ├── cents_to_rand.sql        portable money conversion
│   └── generate_schema_name.sql custom schemas used verbatim
├── models/
│   ├── staging/                 one view per source table, plus sources and tests
│   ├── intermediate/            priced order lines, payments per order
│   ├── marts/                   fct_orders, dim_customers, unit test
│   └── docs.md                  docs blocks
├── seeds/                       synthetic shop data (all invented)
├── tests/                       singular data tests
├── scripts/
│   ├── generate_seeds.py        rebuilds the seed CSVs deterministically
│   └── slim_ci_demo.sh          the end-to-end Slim CI demonstration
├── snowflake/
│   ├── github-actions-slim-ci.yml  TEMPLATE, not run by this repository
│   └── setup.sql                   grants and failed-run recovery
└── .github/workflows/ci.yml     the CI that runs on every push and pull request
```

## What is tested

CI (`.github/workflows/ci.yml`, on `ubuntu-latest`) runs on every push to `main` and every pull request:

1. Regenerates the seeds and fails if they differ from the committed CSV files.
2. `make build`: loads the seeds and runs `dbt build` on DuckDB, covering 7 views, 2 tables, 28 data tests and 1 unit test.
3. `make slim-ci`: the full Slim CI demonstration, which fails unless CI builds exactly the four expected models, the CI schema holds exactly those four relations, and `fct_orders` reads its unchanged inputs from the production schema.

Tested with dbt-core 1.12.7, dbt-duckdb 1.11.1 and DuckDB 2.0.1.

Limits of what was verified:

- **Nothing in this repository has run against a Snowflake account.** That covers the GitHub Actions template, `snowflake/setup.sql`, and the models compiled for Snowflake.
- **The `snow` commands are from Snowflake's documentation.** Their arguments were checked with Snowflake CLI 3.34.0, and `snow dbt deploy` accepted `dbt_projects_profiles.yml`, both against a placeholder account that cannot log in.
- **Both workflow files pass [actionlint](https://github.com/rhysd/actionlint).**
- **The SQL avoids DuckDB-only syntax and uses dbt's cross-database `datediff` macro,** but it has not been executed on Snowflake.

---

Built by Cloudcentrix, cloud and data engineering in South Africa. https://cloudcentrix.co.za
