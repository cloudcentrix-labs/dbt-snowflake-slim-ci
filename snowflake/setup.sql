-- One-off setup for Slim CI with dbt Projects on Snowflake.
-- Not run from this repository. Replace the placeholder names with your own.

-- 1. Let the CI role read the production project's run artifacts.
--    Without MONITOR, SYSTEM$DBT_GET_LAST_SUCCESSFUL_RUN_TARGET cannot see them.
GRANT MONITOR ON DBT PROJECT ANALYTICS.DBT.SHOP_ANALYTICS_PROD
  TO ROLE TRANSFORMER_CI;

-- 2. The CI role also needs the warehouse, its own CI schema, and read access
--    to the production relations that deferred ref() calls resolve to.
--    Grant those through your usual access roles.

-- 3. Recovering a failed production run: rebuild only what errored and its
--    downstream models, using the state of the last failed run.
EXECUTE DBT PROJECT ANALYTICS.DBT.SHOP_ANALYTICS_PROD
  ARGS = 'build --state ./imports/state --select result:error+'
  IMPORTS = (
    SYSTEM$DBT_GET_LAST_FAILED_RUN_TARGET(
      'ANALYTICS.DBT.SHOP_ANALYTICS_PROD',
      'run,build'
    ) AS 'state'
  );
