# GitHub Project — Issue Cards
# Woba Analytics: Bookings Semantic Layer
#
# Copy each issue below into GitHub Issues.
# Labels suggested: setup, modeling, dbt, testing, analytics, python, ci-cd, docs
# Milestone: v1.0 — Technical Assessment Delivery

---

## 🏗️ EPIC 1: Project Foundation

---

### Issue #1 — Initialize dbt project structure and configuration

**Labels:** `setup`, `priority:high`
**Milestone:** v1.0

**Description:**
Set up the foundational dbt project with proper directory structure, configuration files, and development tooling.

**Acceptance Criteria:**
- [ ] `dbt_project.yml` configured for Athena/Iceberg (materialization defaults, schema routing, vars)
- [ ] `profiles.yml` with dev and prod targets pointing to Athena
- [ ] `packages.yml` with dbt_utils, dbt_expectations, dbt_date
- [ ] `.gitignore` excluding target/, dbt_packages/, logs/, .env
- [ ] `.sqlfluff` linter configuration for Athena dialect
- [ ] Directory structure: `models/{staging,intermediate,marts/{core,analytics}}`, `macros/`, `tests/{singular,generic}`, `snapshots/`, `seeds/`, `analyses/`, `scripts/`
- [ ] Empty `.gitkeep` files in placeholder directories

**Commit message:**
```
feat(setup): initialize dbt project structure and configuration

- Configure dbt_project.yml for Athena/Iceberg with Medallion layer defaults
- Add profiles.yml with dev/prod Athena targets
- Add packages.yml (dbt_utils, dbt_expectations, dbt_date)
- Set up sqlfluff, gitignore, and directory scaffold
```

---

### Issue #2 — Define raw sources and freshness monitoring

**Labels:** `setup`, `modeling`, `priority:high`
**Milestone:** v1.0

**Description:**
Create the `_sources.yml` file defining all raw source tables (provided + inferred), including column-level documentation and freshness checks.

**Acceptance Criteria:**
- [ ] Source `raw_bookings` defined with tables: bookings, spaces, companies, plans
- [ ] Source `raw_bookings_inferred` defined with tables: users, booking_types, booking_statuses, groups
- [ ] All columns documented with descriptions
- [ ] `loaded_at_field` set to `_airbyte_extracted_at`
- [ ] Freshness: warn after 12h, error after 24h
- [ ] Primary key tests (unique + not_null) on source tables

**Commit message:**
```
feat(sources): define raw sources with freshness and inferred tables

- Document raw_bookings source (bookings, spaces, companies, plans)
- Add inferred source tables (users, booking_types, booking_statuses, groups)
- Configure source freshness monitoring (warn: 12h, error: 24h)
- Add column-level descriptions and PK tests
```

---

## 📐 EPIC 2: Staging Layer

---

### Issue #3 — Create staging models for provided source tables

**Labels:** `modeling`, `dbt`, `priority:high`
**Milestone:** v1.0

**Description:**
Build staging models (views) for the four source tables provided in the brief: bookings, spaces, companies, plans. Staging models handle type casting, column renaming, and basic cleaning.

**Acceptance Criteria:**
- [ ] `stg_bookings.sql` — cast all columns, rename for clarity (e.g., `credits` → `credits_consumed`, `check_in_datetime` → `checked_in_at`)
- [ ] `stg_spaces.sql` — normalize strings with lower/trim, cast coordinates to double
- [ ] `stg_companies.sql` — clean company_name, normalize industry
- [ ] `stg_plans.sql` — cast monetary values to decimal(18,2)
- [ ] All models materialized as `view`
- [ ] No business logic in staging — only type casting and renaming

**Commit message:**
```
feat(staging): add staging models for bookings, spaces, companies, plans

- Implement source-conformed cleaning and type casting
- Rename columns for semantic clarity
- Materialize as views to avoid data duplication
```

---

### Issue #4 — Create staging models for inferred source tables

**Labels:** `modeling`, `dbt`, `priority:medium`
**Milestone:** v1.0

**Description:**
Build staging models for tables inferred from foreign keys and business context: users, booking_types, booking_statuses, groups.

**Acceptance Criteria:**
- [ ] `stg_users.sql` — user_id, company_id, user_name, email, user_role, is_active
- [ ] `stg_booking_types.sql` — booking_type_id, booking_type_name, description
- [ ] `stg_booking_statuses.sql` — status_id, status_name, is_terminal_status
- [ ] `stg_groups.sql` — group_id, group_name, is_active
- [ ] All materialized as views

**Commit message:**
```
feat(staging): add staging models for inferred tables (users, types, statuses, groups)

- Model inferred entities from FK analysis on bookings table
- Document assumptions about schema structure
```

---

### Issue #5 — Add staging layer schema tests and documentation

**Labels:** `testing`, `dbt`, `priority:medium`
**Milestone:** v1.0

**Description:**
Create `_staging__schema.yml` with tests and documentation for all staging models.

**Acceptance Criteria:**
- [ ] unique + not_null on all primary keys
- [ ] dbt_expectations range test on `credits_consumed` (0-10000)
- [ ] dbt_expectations range test on `monthly_credits` (>= 0)
- [ ] not_null on `stg_users.company_id`
- [ ] Model-level descriptions for all staging models

**Commit message:**
```
test(staging): add schema tests and documentation for staging layer

- Add PK integrity tests (unique, not_null) for all staging models
- Add range validations via dbt_expectations
- Document all models with descriptions
```

---

## ⭐ EPIC 3: Core Dimensional Model (Star Schema)

---

### Issue #6 — Create SCD Type 2 snapshot for spaces

**Labels:** `modeling`, `dbt`, `priority:high`
**Milestone:** v1.0

**Description:**
Implement dbt snapshot for the spaces table to capture historical changes in tier, capacity, and category — enabling SCD Type 2 tracking in `dim_spaces`.

**Acceptance Criteria:**
- [ ] `snapshots/snap_spaces.sql` using timestamp strategy on `updated_at`
- [ ] `invalidate_hard_deletes: true`
- [ ] Target schema: snapshots
- [ ] Produces `dbt_valid_from`, `dbt_valid_to`, `dbt_scd_id`

**Commit message:**
```
feat(snapshots): add SCD Type 2 snapshot for spaces dimension

- Track historical changes in tier, capacity, category, quality_level
- Use timestamp strategy on updated_at with hard delete invalidation
```

---

### Issue #7 — Build dim_spaces (SCD Type 2)

**Labels:** `modeling`, `dbt`, `priority:high`
**Milestone:** v1.0

**Description:**
Create the spaces dimension with SCD Type 2 versioning from the snapshot, including surrogate key generation and current version flag.

**Acceptance Criteria:**
- [ ] Surrogate key: `generate_surrogate_key(['space_id', 'dbt_valid_from'])`
- [ ] SCD boundaries: `valid_from`, `valid_to`, `is_current_version`
- [ ] All space attributes preserved (geography, classification, capacity)
- [ ] Incremental merge on `space_surrogate_key`
- [ ] Iceberg table type

**Commit message:**
```
feat(core): build dim_spaces with SCD Type 2 versioning

- Generate surrogate key from space_id + valid_from
- Track tier, category, capacity changes with validity windows
- Enable point-in-time joins from fact_bookings
```

---

### Issue #8 — Build dim_companies (SCD Type 1)

**Labels:** `modeling`, `dbt`, `priority:high`
**Milestone:** v1.0

**Description:**
Create the companies dimension with SCD Type 1 (overwrite) and derived `company_size_segment`.

**Acceptance Criteria:**
- [ ] Overwrite on `company_id` via incremental merge
- [ ] Derived `company_size_segment` (micro/small/medium/large/enterprise)
- [ ] Iceberg table type

**Commit message:**
```
feat(core): build dim_companies with SCD Type 1 and size segmentation

- Overwrite-in-place for company attributes
- Derive company_size_segment from registered_employee_count
```

---

### Issue #9 — Build dim_plans, dim_users, and reference dimensions

**Labels:** `modeling`, `dbt`, `priority:high`
**Milestone:** v1.0

**Description:**
Create remaining dimensions: dim_plans (SCD1 with cost_per_credit), dim_users (SCD1), dim_booking_types (table), dim_booking_statuses (table), dim_groups (table), dim_date (generated).

**Acceptance Criteria:**
- [ ] `dim_plans` — derived `cost_per_credit_brl`, incremental merge
- [ ] `dim_users` — SCD Type 1, FK to company_id
- [ ] `dim_booking_types` — full refresh (table)
- [ ] `dim_booking_statuses` — full refresh (table)
- [ ] `dim_groups` — full refresh (table)
- [ ] `dim_date` — generated via `dbt_date.get_date_dimension` (2020-2030)

**Commit message:**
```
feat(core): build dim_plans, dim_users, dim_date, and reference dimensions

- dim_plans: SCD1 with derived cost_per_credit_brl
- dim_users: SCD1 with company FK
- dim_date: generated calendar 2020-2030
- Reference dims: booking_types, booking_statuses, groups (full refresh)
```

---

### Issue #10 — Build fact_bookings (core fact table)

**Labels:** `modeling`, `dbt`, `priority:critical`
**Milestone:** v1.0

**Description:**
Create the central fact table with transaction grain (one row per booking), SCD Type 2 point-in-time join to dim_spaces, derived measures, and degenerate dimensions.

**Acceptance Criteria:**
- [ ] Grain: one row per booking_id
- [ ] SCD2 join: `space_surrogate_key` via valid_from/valid_to window
- [ ] Derived measures: `duration_minutes`, `check_in_distance_km` (haversine), `booking_outcome`
- [ ] Degenerate dims: `booking_platform`, `is_cancelled`, `is_no_show`, `is_future_booking`
- [ ] Incremental merge on `booking_id`, partitioned by `booking_month`
- [ ] `on_schema_change: append_new_columns`

**Commit message:**
```
feat(core): build fact_bookings with SCD2 join and derived measures

- Transaction grain: one row per booking event
- Point-in-time join to dim_spaces via validity windows
- Derive duration_minutes, check_in_distance_km (haversine), booking_outcome
- Partition by booking_month for Iceberg scan pruning
- Incremental merge strategy for late-arriving updates
```

---

### Issue #11 — Add core layer schema tests and documentation

**Labels:** `testing`, `dbt`, `priority:high`
**Milestone:** v1.0

**Description:**
Create `_core__schema.yml` with comprehensive tests for all core models.

**Acceptance Criteria:**
- [ ] PK tests on all dimensions and fact
- [ ] Relationship tests (fact → dimensions)
- [ ] accepted_values on booking_outcome, company_size_segment, is_current_version
- [ ] dbt_expectations range tests on duration_minutes, total_seats
- [ ] Model-level descriptions explaining grain and SCD strategy

**Commit message:**
```
test(core): add schema tests and documentation for dimensional model

- PK integrity, FK relationships, accepted_values, range validations
- Document grain, SCD strategy, and degenerate dimensions
```

---

## 📊 EPIC 4: Analytics Marts

---

### Issue #12 — Build mart_credit_utilization (Part 2 analytical query)

**Labels:** `analytics`, `dbt`, `priority:critical`
**Milestone:** v1.0

**Description:**
Create the credit utilization mart answering: "Credit utilization rate per company over the last 3 months, segmented by plan type, compared to the overall average."

**Acceptance Criteria:**
- [ ] Grain: company × plan × month
- [ ] Metrics M01-M10: consumed, available, utilization rate, monetary, per-booking avg, benchmarks
- [ ] Window function for overall average and percentile rank
- [ ] `is_low_utilization` flag (< 30%) for churn pipeline
- [ ] Incremental merge, partitioned by `reference_month`

**Commit message:**
```
feat(analytics): build mart_credit_utilization with benchmark metrics

- Answer core analytical query: utilization by company × plan × month
- Compute overall average and percentile rank via window functions
- Flag low utilization (< 30%) for churn detection pipeline
- Metrics M01-M10
```

---

### Issue #13 — Build mart_space_performance (Part 3 Scenario A)

**Labels:** `analytics`, `dbt`, `priority:high`
**Milestone:** v1.0

**Description:**
Create the space performance mart supporting the Operations Head dashboard with 20 KPIs.

**Acceptance Criteria:**
- [ ] Grain: space × month
- [ ] Metrics M11-M30: volume, rates, revenue, engagement, platform mix, occupancy
- [ ] Uses `safe_divide` macro for all rate calculations
- [ ] Incremental merge, partitioned by `reference_month`

**Commit message:**
```
feat(analytics): build mart_space_performance for operations dashboard

- Monthly space KPIs: occupancy, cancellation, no-show, revenue, engagement
- Metrics M11-M30
- Supports Part 3 Scenario A dashboard requirements
```

---

### Issue #14 — Build mart_company_health (RFM + churn scoring)

**Labels:** `analytics`, `dbt`, `priority:high`
**Milestone:** v1.0

**Description:**
Create company health mart combining RFM segmentation, churn risk scoring, and cross-sell/expansion signals.

**Acceptance Criteria:**
- [ ] Grain: company × month (snapshot)
- [ ] RFM: recency, frequency, monetary scores (1-5 quintiles) + segment classification
- [ ] Churn risk: composite score (0-100) + tier (low/medium/high/critical)
- [ ] Cross-sell: distinct space types, cities, expansion signal
- [ ] Metrics M31-M50

**Commit message:**
```
feat(analytics): build mart_company_health with RFM and churn scoring

- RFM segmentation: champion/loyal/promising/at_risk/hibernating/lost
- Churn risk composite score (0-100) with actionable tiers
- Cross-sell and expansion signals
- Metrics M31-M50
```

---

### Issue #15 — Build mart_cohort_retention

**Labels:** `analytics`, `dbt`, `priority:medium`
**Milestone:** v1.0

**Description:**
Create cohort retention analysis at the company level.

**Acceptance Criteria:**
- [ ] Grain: cohort_month × months_since_signup (0-12)
- [ ] Cohort = month of first booking per company
- [ ] Metrics: cohort_size, retained_companies, retention_rate

**Commit message:**
```
feat(analytics): build mart_cohort_retention for company retention curves

- Track monthly retention by signup cohort
- 12-month retention window per cohort
```

---

### Issue #16 — Add analytics marts schema tests, documentation, and exposures

**Labels:** `testing`, `docs`, `dbt`, `priority:high`
**Milestone:** v1.0

**Description:**
Create `_analytics__schema.yml` with tests, documentation, and exposure definitions for downstream consumers.

**Acceptance Criteria:**
- [ ] PK tests on all marts
- [ ] Range tests on utilization, occupancy, churn score, retention rate
- [ ] accepted_values on rfm_segment, churn_risk_tier
- [ ] FK relationships to dim_companies
- [ ] Exposures: operations_dashboard, churn_detection_pipeline, space_recommendation_feature

**Commit message:**
```
test(analytics): add tests, documentation, and exposures for analytics marts

- Schema tests with dbt_expectations range validations
- Define exposures for BI, Python pipeline, and product feature
- Document all metrics and grain definitions
```

---

## 🔧 EPIC 5: Macros & Reusable Components

---

### Issue #17 — Create custom macros (safe_divide, schema naming, utilities)

**Labels:** `dbt`, `priority:medium`
**Milestone:** v1.0

**Description:**
Build reusable macros for the project: null-safe division, production schema naming, incremental filter helper, and logging.

**Acceptance Criteria:**
- [ ] `safe_divide(numerator, denominator, decimal_places)` — null-safe division
- [ ] `generate_schema_name` — clean schema names in prod, prefixed in dev
- [ ] `incremental_filter(timestamp_column, lookback_hours)` — standard incremental WHERE
- [ ] `union_relations(relations)` — multi-source union helper
- [ ] `log_model_timing()` — post-hook observability
- [ ] All macros documented with usage examples in comments

**Commit message:**
```
feat(macros): add safe_divide, schema naming, and utility macros

- safe_divide: null-safe division for rate calculations
- generate_schema_name: clean prod schemas, prefixed dev schemas
- incremental_filter: consistent lookback window for late-arriving data
- union_relations, log_model_timing: extensibility helpers
```

---

## 🧪 EPIC 6: Testing & Data Quality

---

### Issue #18 — Implement singular tests (business rule validations)

**Labels:** `testing`, `priority:high`
**Milestone:** v1.0

**Description:**
Create singular tests that validate critical business rules that cannot be expressed as generic schema tests.

**Acceptance Criteria:**
- [ ] `assert_cancelled_bookings_no_checkin` — cancelled + check-in = data error
- [ ] `assert_checkout_after_checkin` — temporal consistency
- [ ] `assert_no_show_bookings_no_checkin` — no-show + check-in = contradiction
- [ ] `assert_future_bookings_no_checkin` — future + check-in = stale flag
- [ ] `assert_spaces_single_current_version` — SCD2 integrity
- [ ] Each test has a header comment explaining the business rule and severity

**Commit message:**
```
test(singular): add business rule validations for booking integrity

- Validate cancelled/no-show/future bookings have no check-in
- Assert checkout always after checkin (temporal consistency)
- Ensure SCD Type 2 produces exactly one current version per space
```

---

### Issue #19 — Implement custom generic test

**Labels:** `testing`, `dbt`, `priority:medium`
**Milestone:** v1.0

**Description:**
Create a reusable generic test `positive_when` that asserts a column is positive when another column matches a condition.

**Acceptance Criteria:**
- [ ] `tests/generic/test_positive_when.sql` with Jinja parameters
- [ ] Documented usage example in comments
- [ ] Applicable to: credits_consumed > 0 when booking_outcome = 'completed'

**Commit message:**
```
test(generic): add reusable positive_when conditional assertion

- Generic test: assert column > 0 when condition_column = condition_value
- Enables declarative business rule testing in schema.yml
```

---

## 🐍 EPIC 7: Python Pipeline

---

### Issue #20 — Build churn detection Python script

**Labels:** `python`, `priority:high`
**Milestone:** v1.0

**Description:**
Create a Python script that reads credit utilization data, identifies companies with utilization < 30%, and outputs a structured file for CRM/alerting consumption.

**Acceptance Criteria:**
- [ ] CLI with argparse (--input, --output, --threshold, --format)
- [ ] Input validation (required columns check)
- [ ] Simulated sample data generation for demo
- [ ] Risk tier classification (critical/high/medium)
- [ ] Recommended action mapping per tier
- [ ] JSON output with metadata (timestamp, version, risk distribution)
- [ ] CSV output option
- [ ] Proper logging throughout
- [ ] Clean, documented, PEP 8 compliant code

**Commit message:**
```
feat(python): add churn detection pipeline for low-utilization companies

- CLI tool: reads utilization data, flags companies < 30% threshold
- Risk tier classification with recommended CSM actions
- Structured JSON/CSV output for CRM integration
- Includes simulated sample data for demonstration
```

---

## 🚀 EPIC 8: CI/CD

---

### Issue #21 — Implement GitHub Actions CI workflow (PR validation)

**Labels:** `ci-cd`, `priority:high`
**Milestone:** v1.0

**Description:**
Create CI workflow that runs on pull requests to validate code quality before merge.

**Acceptance Criteria:**
- [ ] Trigger on PR to main (only when models/macros/tests/snapshots change)
- [ ] Install dbt + sqlfluff
- [ ] `dbt compile` — syntax validation
- [ ] `sqlfluff lint` — SQL style (warn-only)
- [ ] `dbt build --select state:modified+` — build only changed models
- [ ] `dbt test --select state:modified+` — test changed models
- [ ] `dbt docs generate` — catch documentation errors
- [ ] Upload artifacts (manifest, run_results)
- [ ] Comment PR with pass/fail/warn counts

**Commit message:**
```
ci: add GitHub Actions PR validation workflow

- Compile, lint, build, and test modified models on pull request
- State-based selection for fast CI (only changed + downstream)
- Auto-comment PR with test results summary
```

---

### Issue #22 — Implement GitHub Actions CD workflow (production deploy)

**Labels:** `ci-cd`, `priority:high`
**Milestone:** v1.0

**Description:**
Create CD workflow that deploys to production on merge to main.

**Acceptance Criteria:**
- [ ] Trigger on push to main
- [ ] Download previous manifest for state comparison
- [ ] `dbt snapshot` — run before build (SCD2 dependency)
- [ ] `dbt build --target prod` — full production build
- [ ] `dbt source freshness` — validate ingestion
- [ ] Save manifest artifact for next run
- [ ] `dbt docs generate`
- [ ] On failure: create GitHub issue with commit hash and run link

**Commit message:**
```
ci: add GitHub Actions production deploy workflow

- Snapshot-first execution order for SCD2 dependencies
- Full production build with source freshness validation
- Manifest persistence for state-based CI comparison
- Auto-create GitHub issue on deploy failure
```

---

## 📝 EPIC 9: Documentation

---

### Issue #23 — Write comprehensive README.md

**Labels:** `docs`, `priority:critical`
**Milestone:** v1.0

**Description:**
Create the project README covering all four parts of the technical assessment with architectural decisions, trade-offs, and the complete metrics catalog.

**Acceptance Criteria:**
- [ ] Project overview and directory structure
- [ ] Architecture diagram (staging → core → analytics)
- [ ] **Part 1:** Dimensional model diagram, grain table, SCD justifications, missing tables analysis, AI recommendation impact
- [ ] **Part 2:** Materialization strategy table, testing strategy (4 levels), analytical query explanation, Python pipeline usage
- [ ] **Part 3 Scenario A:** Response to Head of Ops, questions, risks, proposed datasets
- [ ] **Part 3 Scenario B:** Feature tables, data contracts, batch vs real-time trade-offs
- [ ] **Part 4:** CI/CD pipeline overview, design decisions
- [ ] **Metrics catalog:** All 50 metrics with formula and business purpose
- [ ] **AI usage disclosure:** Tools used, my role vs AI role, what I would improve
- [ ] How to run section

**Commit message:**
```
docs: add comprehensive README with architecture, decisions, and metrics catalog

- Cover all 4 parts of technical assessment
- Document 50 metrics across 4 analytical marts
- Include AI usage disclosure per Woba guidelines
- Architecture diagrams, SCD justifications, data contracts
```

---

### Issue #24 — Add dimensional model diagram (dbdiagram.io)

**Labels:** `docs`, `modeling`, `priority:medium`
**Milestone:** v1.0

**Description:**
Create a visual dimensional model diagram using dbdiagram.io and embed the image/link in the README.

**Acceptance Criteria:**
- [ ] All 9 tables represented (1 fact + 8 dimensions)
- [ ] Relationships with cardinality markers
- [ ] SCD Type 2 fields highlighted on dim_spaces
- [ ] Degenerate dimensions annotated on fact_bookings
- [ ] Export as PNG and add to `docs/` directory
- [ ] Update README to reference the diagram

**Commit message:**
```
docs: add dimensional model diagram via dbdiagram.io

- Visual star schema with fact_bookings at center
- Highlight SCD Type 2 versioning on dim_spaces
- Annotate degenerate dimensions and derived measures
```

---

## 🎯 Suggested Commit Order (Branch Strategy)

```
main
 └── feat/project-setup          → Issues #1, #2         → PR #1
 └── feat/staging-layer           → Issues #3, #4, #5     → PR #2
 └── feat/macros                  → Issue #17              → PR #3
 └── feat/core-dimensions         → Issues #6, #7, #8, #9 → PR #4
 └── feat/core-fact               → Issues #10, #11        → PR #5
 └── feat/analytics-marts         → Issues #12-#16         → PR #6
 └── feat/testing                 → Issues #18, #19        → PR #7
 └── feat/python-pipeline         → Issue #20              → PR #8
 └── feat/ci-cd                   → Issues #21, #22        → PR #9
 └── docs/readme-and-diagrams     → Issues #23, #24        → PR #10
```

Each PR merges into main, simulating a professional workflow 
where each logical unit is reviewed before integration.
