# Manual schema updates
Keep reviewed, numbered, forward-only SQL changes here (001_description.sql, 002_description.sql, ...).
Baseline schema.sql + seed.sql are for a fresh database. Apply each update once in order after the baseline; never rerun the baseline on an existing database. Document the order and verification in the PR. Back up production before DDL; MySQL DDL can implicitly commit. No Flyway or automatic migration runner is included.
