.PHONY: seeds build slim-ci docs clean

# Load the raw layer. In production this is Snowpipe or a connector.
seeds:
	dbt seed

# Build every model and run every test against the prod target.
build: seeds
	dbt build --exclude resource_type:seed

# Production run, pull request change, Slim CI build, assertions.
slim-ci:
	./scripts/slim_ci_demo.sh

docs:
	dbt docs generate

clean:
	dbt clean
	rm -f warehouse.duckdb
