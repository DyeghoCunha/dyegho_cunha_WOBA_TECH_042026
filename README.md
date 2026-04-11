# Woba Analytics — Bookings Semantic Layer

> Technical assessment for the **Analytics Engineer** position at Woba.  
> Author: **Dyegho** | Stack: dbt Core + AWS Athena (Trino) + Apache Iceberg + Airflow

---

## Table of Contents

1. [Project Overview](#project-overview)
2. [Architecture & Layer Strategy](#architecture--layer-strategy)
3. [Part 1 — Dimensional Modeling (35%)](#part-1--dimensional-modeling-35)
4. [Part 2 — dbt in Practice (35%)](#part-2--dbt-in-practice-35)
5. [Part 3 — Collaboration & Data as a Product (20%)](#part-3--collaboration--data-as-a-product-20)
6. [Part 4 — Bonus: CI/CD (10%)](#part-4--bonus-cicd-10)
7. [Metrics Catalog](#metrics-catalog)
8. [AI Usage Disclosure](#ai-usage-disclosure)
9. [How to Run](#how-to-run)

---

## Project Overview

This project implements the **semantic layer for the Bookings domain** — the core of Woba's operation. It transforms raw data ingested into S3 (via Airbyte/DLT) into a structured, tested, documented analytical layer that serves multiple consumers: Power BI dashboards, ad-hoc analysis, a churn detection pipeline, and a future AI-powered space recommendation engine.

### Project Structure

```
woba-analytics/
├── .github/workflows/
│   ├── ci.yml                          # PR validation (lint, compile, test modified)
│   └── cd.yml                          # Production deploy on merge to main
├── models/
│   ├── staging/                        # Source-conformed cleaning & typing (views)
│   │   ├── _sources.yml                # Source definitions + freshness
│   │   ├── _staging__schema.yml        # Tests & docs for staging models
│   │   ├── stg_bookings.sql
│   │   ├── stg_spaces.sql
│   │   ├── stg_companies.sql
│   │   ├── stg_plans.sql
│   │   ├── stg_users.sql              # Inferred table
│   │   ├── stg_booking_types.sql      # Inferred table
│   │   ├── stg_booking_statuses.sql   # Inferred table
│   │   └── stg_groups.sql            # Inferred table
│   ├── intermediate/                   # (reserved for complex transformations)
│   └── marts/
│       ├── core/                       # Fact & dimension tables (incremental/Iceberg)
│       │   ├── _core__schema.yml
│       │   ├── fact_bookings.sql
│       │   ├── dim_spaces.sql         # SCD Type 2
│       │   ├── dim_companies.sql      # SCD Type 1
│       │   ├── dim_plans.sql          # SCD Type 1
│       │   ├── dim_users.sql          # SCD Type 1
│       │   ├── dim_booking_types.sql  # Reference (full refresh)
│       │   ├── dim_booking_statuses.sql
│       │   ├── dim_groups.sql
│       │   └── dim_date.sql           # Generated via dbt_date
│       └── analytics/                  # Business-facing marts
│           ├── _analytics__schema.yml  # Tests, docs, exposures
│           ├── mart_credit_utilization.sql
│           ├── mart_space_performance.sql
│           ├── mart_company_health.sql
│           └── mart_cohort_retention.sql
├── macros/
│   ├── safe_divide.sql                # Null-safe division
│   ├── generate_schema_name.sql       # Clean schema naming in prod
│   └── utilities.sql                  # incremental_filter, union_relations, logging
├── tests/
│   ├── singular/
│   │   ├── assert_cancelled_bookings_no_checkin.sql
│   │   ├── assert_checkout_after_checkin.sql
│   │   ├── assert_no_show_bookings_no_checkin.sql
│   │   ├── assert_future_bookings_no_checkin.sql
│   │   └── assert_spaces_single_current_version.sql
│   └── generic/
│       └── test_positive_when.sql     # Reusable conditional assertion
├── snapshots/
│   └── snap_spaces.sql                # SCD Type 2 change capture for spaces
├── scripts/
│   └── detect_churn_candidates.py     # Part 2 Python pipeline
├── seeds/                              # (placeholder for reference data)
├── analyses/                           # (placeholder for ad-hoc queries)
├── dbt_project.yml
├── packages.yml
├── profiles.yml
└── README.md
```

---

## Architecture & Layer Strategy

```
┌─────────────────────────────────────────────────────────────────────────┐
│                          DATA CONSUMERS                                 │
│   Power BI    │   Ad-hoc SQL    │   Python/ML    │   Product APIs      │
└──────┬────────┴────────┬────────┴───────┬────────┴──────────┬──────────┘
       │                 │                │                   │
┌──────▼─────────────────▼────────────────▼───────────────────▼──────────┐
│  ANALYTICS MARTS (Iceberg, incremental merge)                          │
│  mart_credit_utilization │ mart_space_performance │ mart_company_health │
│  mart_cohort_retention                                                  │
├────────────────────────────────────────────────────────────────────────┤
│  CORE (Star Schema — Iceberg, incremental merge)                       │
│  fact_bookings │ dim_spaces (SCD2) │ dim_companies │ dim_plans │ ...   │
├────────────────────────────────────────────────────────────────────────┤
│  STAGING (Views — source-conformed cleaning & typing)                  │
│  stg_bookings │ stg_spaces │ stg_companies │ stg_plans │ ...          │
├────────────────────────────────────────────────────────────────────────┤
│  RAW (S3 Parquet — ingested via Airbyte/DLT, cataloged in Glue)       │
│  raw_bookings.bookings │ raw_bookings.spaces │ raw_bookings.companies  │
└────────────────────────────────────────────────────────────────────────┘
```

**Why staging → core → analytics (three layers)?**

The staging layer exists as views to avoid data duplication while providing a clean contract between raw ingestion and transformation logic. If a source column is renamed, a type changes, or Airbyte adds metadata columns, only the staging model needs to change — all downstream models are insulated.

The core layer holds the dimensional model (star schema) where grain, keys, and SCD logic are defined. This is the single source of truth.

The analytics layer builds business-oriented aggregations on top of core. These marts are designed for specific consumer needs (dashboards, ML pipelines, product APIs) and can evolve independently without touching the dimensional model.

The intermediate layer is reserved but currently empty. It would be used for complex multi-step transformations (e.g., sessionization of user events, deduplication of CDC streams) that are too heavy for staging but don't belong in core.

---

## Part 1 — Dimensional Modeling (35%)

### Dimensional Model Diagram

```mermaid
erDiagram
    fact_bookings ||--o{ dim_date : "date_id"
    fact_bookings ||--o{ dim_spaces : "space_surrogate_key"
    fact_bookings ||--o{ dim_companies : "company_id"
    fact_bookings ||--o{ dim_plans : "plan_id"
    fact_bookings ||--o{ dim_users : "user_id"
    fact_bookings ||--o{ dim_booking_types : "booking_type_id"
    fact_bookings ||--o{ dim_booking_statuses : "status_id"
    fact_bookings ||--o{ dim_groups : "group_id"
    dim_users ||--o{ dim_companies : "company_id"

    fact_bookings {
        bigint booking_id PK
        integer date_id FK
        bigint space_id FK
        string space_surrogate_key FK
        bigint user_id FK
        bigint company_id FK
        bigint group_id FK
        bigint plan_id FK
        integer booking_type_id FK
        integer status_id FK
        string booking_platform "degenerate dim"
        boolean is_cancelled "degenerate dim"
        boolean is_no_show "degenerate dim"
        boolean is_future_booking "degenerate dim"
        string booking_outcome "derived"
        decimal credits_consumed "measure"
        decimal credits_monetary_value "measure"
        integer duration_minutes "measure"
        double check_in_distance_km "measure"
        timestamp checked_in_at
        timestamp checked_out_at
        string booking_month "partition key"
        timestamp booking_created_at
        timestamp booking_updated_at
    }

    dim_spaces {
        string space_surrogate_key PK
        bigint space_id NK
        string space_name
        string city
        string neighborhood
        string tier "SCD tracked"
        string category "SCD tracked"
        string quality_level "SCD tracked"
        integer total_seats "SCD tracked"
        integer available_seats "SCD tracked"
        integer total_private_rooms "SCD tracked"
        boolean is_current_version
        timestamp valid_from
        timestamp valid_to
    }

    dim_companies {
        bigint company_id PK
        string company_name
        string industry
        integer registered_employee_count
        string company_size_segment "derived"
        boolean is_active
    }

    dim_plans {
        bigint plan_id PK
        string plan_name
        string plan_type
        integer monthly_credits
        decimal monthly_plan_value_brl
        decimal cost_per_credit_brl "derived"
        boolean is_active
    }

    dim_users {
        bigint user_id PK
        bigint company_id FK
        string user_name
        string email
        string user_role
        boolean is_active
    }

    dim_booking_types {
        integer booking_type_id PK
        string booking_type_name
        boolean is_active
    }

    dim_booking_statuses {
        integer status_id PK
        string status_name
        boolean is_terminal_status
    }

    dim_groups {
        bigint group_id PK
        string group_name
        boolean is_active
    }

    dim_date {
        date date_day PK
        integer year
        integer month
        integer day_of_week
        boolean is_weekend
    }
```

### Grain Definition

| Table | Grain | Description |
|-------|-------|-------------|
| `fact_bookings` | One row per booking event | Each record represents a single reservation of a workspace by a user. A booking is uniquely identified by `booking_id`. |
| `mart_credit_utilization` | One row per company × plan × month | Aggregated credit consumption and utilization metrics at the monthly level. |
| `mart_space_performance` | One row per space × month | Monthly operational KPIs for each coworking space. |
| `mart_company_health` | One row per company × month | Monthly snapshot of company health including RFM scores and churn risk. |
| `mart_cohort_retention` | One row per cohort × months_since_signup | Retention curve for each company signup cohort. |

### SCD Strategy

| Dimension | SCD Type | Justification |
|-----------|----------|---------------|
| `dim_spaces` | **Type 2** (snapshot-based) | The test brief explicitly states that spaces change tier, capacity, and category over time. These changes directly impact analytical outcomes (revenue per seat, occupancy rates, tier-based segmentation). Historical bookings must be attributed to the space profile that was active at reservation time. A surrogate key (`space_surrogate_key`) enables point-in-time joins. |
| `dim_companies` | **Type 1** (overwrite) | Company attributes like name and industry change infrequently and historical versions are not analytically relevant. The `company_id` at booking time is already captured in `fact_bookings`, preserving the association. If tracking historical industry changes or employee count growth becomes necessary, this can be upgraded to Type 2 by adding a snapshot. |
| `dim_plans` | **Type 1** (overwrite) | Plan metadata is reference data. Since each booking already stores `plan_id` at transaction time, the plan-to-booking relationship is preserved even if plan details are updated. If pricing history tracking becomes a requirement (e.g., for revenue recognition), a Type 2 upgrade via snapshot is straightforward. |
| `dim_users` | **Type 1** (overwrite) | User profile changes (name, role) are not analytically significant for bookings analysis. Company assignment at booking time is captured in `fact_bookings.company_id`. |
| `dim_booking_types`, `dim_booking_statuses`, `dim_groups` | **Type 0** (full refresh) | Low cardinality reference tables. Full refresh on each run is cheap and avoids unnecessary complexity. |
| `dim_date` | **N/A** (static table) | Pre-generated date dimension covering 2020-2030. Rebuilt only when additional date attributes are needed. |

### Degenerate Dimensions

The following attributes live directly on `fact_bookings` rather than in separate dimension tables:

- **`booking_platform`** (web, ios, android): Only 3 possible values. A separate dimension would add a join for zero analytical benefit.
- **`is_cancelled`, `is_no_show`, `is_future_booking`**: Boolean flags that are used primarily for filtering in WHERE clauses. Keeping them on the fact enables efficient predicate pushdown in Athena/Iceberg.
- **`booking_outcome`**: A derived classification that summarizes the lifecycle state of the booking. Computed at transformation time to avoid repetitive CASE logic in every downstream query.

### Missing Tables — What I Would Request

The raw schema provided covers only `bookings`, `spaces`, `companies`, and `plans`. Through the foreign keys on `bookings` and the business context described in the brief, I inferred that the following tables must exist in the MySQL application database:

1. **`users`** — Referenced by `bookings.user_id`. Critical for user-level analysis, active user ratios, and the recommendation feature. I would need: `user_id`, `company_id`, `user_name`, `email`, `role`, `is_active`, `created_at`, `updated_at`.

2. **`booking_types`** — Referenced by `bookings.booking_type_id`. Needed to distinguish day passes from meeting rooms from private offices. I would need: `booking_type_id`, `booking_type_name`, `description`, `is_active`.

3. **`booking_statuses`** — Referenced by `bookings.status_id`. The brief mentions status lifecycle (confirmed, completed, cancelled, no-show, expired). I would need: `status_id`, `status_name`, `description`, `is_terminal`.

4. **`groups`** — Referenced by `bookings.group_id`. Space groups or networks. I would need: `group_id`, `group_name`, `is_active`, `created_at`, `updated_at`.

5. **Tables not referenced by FK but likely relevant:**
   - **`booking_reasons`** — The brief mentions "motivos de reserva." If the app captures why a user is booking (team meeting, focus work, client meeting), this is valuable for the recommendation engine.
   - **`packages`** — The brief mentions "pacotes." Likely relates to credit bundles or promotional offers. Needed for accurate credit utilization analysis.
   - **`space_amenities`** — For the recommendation feature, knowing which amenities a space offers (meeting rooms, phone booths, parking, coffee) is essential.
   - **Hubspot CRM data** — Company lifecycle stage, deal value, CSM owner. Critical for churn analysis and customer health scoring.
   - **Segment events** — User behavioral data (page views, search queries, app interactions). Essential for real-time recommendation and engagement scoring.

**How I would conduct this conversation:**

I would set up a 30-minute sync with the backend engineering lead and the product manager for the bookings domain. The agenda would be:

1. Walk through the `bookings` table together and confirm the meaning of every FK (especially `group_id` and `status_id` — are statuses truly a separate table or an enum?).
2. Get the full schema dump of all tables in the bookings MySQL database. I would run `SHOW TABLES` and `DESCRIBE` on each to understand the complete data landscape.
3. Ask about data volume and change frequency for each table — this directly impacts SCD strategy and materialization choices.
4. Understand the booking lifecycle state machine: what transitions are possible? Can a booking go from cancelled back to confirmed? This affects how I handle incremental updates.
5. Ask about the Hubspot and Segment data: what is the sync frequency, what entities are available, and is there a reliable join key to the application data (email, company_id)?

I would frame this as "I want to build this right the first time so we don't have to rebuild it in 3 months" — not as "I'm blocked."

### Impact of an AI Recommendation Feature on Modeling

If the Woba product team builds a space recommendation engine, the modeling decisions shift in several ways:

**What changes:**

1. **Denormalized feature tables.** An ML model or rule-based engine doesn't want to join 8 dimension tables at inference time. I would create a dedicated `feature_store_user_space_affinity` table that pre-computes user-level features: preferred space types, average distance traveled, booking frequency by day-of-week, preferred tier, top 5 spaces by visit count. This table would be a wide, denormalized mart optimized for row-level lookups.

2. **Embeddings-ready structures.** If the recommendation moves to a vector-based approach, I would prepare space and user embedding input tables: space features (lat/long, amenities, tier, category, avg rating) and user features (booking history vector, company industry, preferred times). These would feed into a feature engineering pipeline outside dbt.

3. **Latency requirements.** BI is fine with T+1 data. A recommendation engine serving live suggestions needs lower latency. This pushes toward either: (a) a materialized Iceberg table refreshed hourly via Airflow, or (b) a reverse ETL pipeline (Hightouch, Census) that syncs pre-computed recommendations to a low-latency store (DynamoDB, Redis).

4. **Grain shift.** The current fact table grain is per-booking. The recommendation feature needs a **per-user × per-space** affinity grain (how likely is user X to enjoy space Y?) and a **per-user × per-time-slot** availability grain (when does user X typically book?).

5. **Data contracts become mandatory.** The product team cannot depend on a column name or data type that might change in the next PR. I would define explicit contracts (covered in Part 3).

---

## Part 2 — dbt in Practice (35%)

### Materialization Strategy

| Layer | Materialization | Rationale |
|-------|----------------|-----------|
| **Staging** | `view` | No data duplication. Staging models are thin SQL wrappers that cast types and rename columns. Running them as views means the raw data is always read fresh from S3/Glue, and we pay zero storage cost. |
| **Core dimensions** | `incremental` (merge) | Dimensions are relatively small but we want to track SCD Type 2 versions incrementally for `dim_spaces`. Using merge on Iceberg with `unique_key` ensures idempotent updates. |
| **Core fact** | `incremental` (merge) | `fact_bookings` can grow to millions of rows. Full refresh would be prohibitively slow and expensive on Athena. The merge strategy on `booking_id` handles late-arriving updates (e.g., a booking's status changes from confirmed to completed hours later). Partition by `booking_month` enables Iceberg scan pruning. |
| **Analytics marts** | `incremental` (merge) | Same reasoning as core. Monthly aggregation marts grow linearly and are partitioned by month. |
| **Reference dims** | `table` | Low cardinality tables (booking types, statuses) are small enough for full refresh every run. |

**Why merge on Iceberg?** Athena 3 (Trino engine) supports Iceberg's `MERGE INTO`, which handles upserts natively. This avoids the delete-and-reinsert pattern that dbt uses on some other warehouses, reducing both cost and execution time. The `on_schema_change: append_new_columns` setting ensures that if a new column is added to a staging model, it propagates downstream without breaking existing runs.

### Testing Strategy

The project implements four levels of testing:

**1. Generic tests (schema.yml)**
Every primary key has `unique` + `not_null`. Foreign keys have `relationships` tests. Categorical columns have `accepted_values`. This is the baseline.

**2. dbt_expectations tests**
Range validations on numeric columns: credit utilization between 0 and 5.0 (allowing >100% for overuse), duration between 0 and 1440 minutes (24h), churn score between 0 and 100. These catch data drift before it propagates to dashboards.

**3. Singular tests (custom business rules)**

| Test | Rule | Why it matters |
|------|------|----------------|
| `assert_cancelled_bookings_no_checkin` | Cancelled bookings cannot have check-in | Contradictory data that would inflate occupancy metrics |
| `assert_checkout_after_checkin` | Check-out must be after check-in | Timezone bugs or system clock issues |
| `assert_no_show_bookings_no_checkin` | No-show bookings cannot have check-in | Contradictory status — data quality issue |
| `assert_future_bookings_no_checkin` | Future bookings cannot have check-in | Stale flag or pipeline lag |
| `assert_spaces_single_current_version` | Each space must have exactly one current SCD2 version | Snapshot logic integrity |

**4. Custom generic test**
`test_positive_when` — A reusable test that asserts a column is positive when another column matches a condition. Example: credits_consumed > 0 when booking_outcome = 'completed'.

**Production monitoring:**

I would integrate dbt test results with the observability stack through three mechanisms:

1. **dbt Cloud or Airflow post-run hooks** that parse `run_results.json` and send test failures to a Slack channel (#data-alerts) with severity tagging. Critical failures (unique key violations, null PKs) page the on-call engineer. Warnings (range violations) go to the channel for async triage.

2. **Source freshness checks** (`dbt source freshness`) running on a separate Airflow DAG every hour. If `raw_bookings.bookings` hasn't been updated in 24 hours, it triggers an alert to both the data team and the engineering team responsible for Airbyte connectors.

3. **Elementary or re_data** (dbt packages for anomaly detection) to monitor row counts, column distributions, and schema changes over time. This catches gradual data drift that point-in-time tests miss.

### Analytical Query — Credit Utilization

The `mart_credit_utilization` model answers the core question directly. See `models/marts/analytics/mart_credit_utilization.sql` for the full implementation. Key design decisions:

- Credits available is estimated as `plan.monthly_credits × active_users_count` (users who actually booked in the period). This is a proxy because we don't have a `company_plan_subscriptions` table that tracks how many seats each company has purchased. I flagged this as a missing table above.
- The overall average is computed as a window function partitioned by month, avoiding a self-join.
- Percentile rank enables BI consumers to build distribution charts without additional computation.
- The `is_low_utilization` flag at < 30% directly feeds the Python churn pipeline.

### Python Pipeline — Churn Detection

See `scripts/detect_churn_candidates.py`. The script:

1. Loads credit utilization data from CSV/JSON (or generates simulated data for demonstration).
2. Validates the input schema (fails fast on missing columns).
3. Filters companies below the configurable threshold (default: 30%).
4. Enriches with derived fields: `credits_wasted`, `wasted_pct`, `risk_tier` (critical/high/medium), `recommended_action`.
5. Outputs a structured JSON payload with metadata (generation timestamp, pipeline version, risk distribution) and candidate records.

The script is designed to be called from Airflow as a `PythonOperator` or `BashOperator`, receiving the input file path and threshold as parameters. The JSON output format is chosen for compatibility with CRM webhooks (Hubspot), Slack notifications, and downstream Python consumers.

```bash
# Run with simulated data
python scripts/detect_churn_candidates.py

# Run with actual mart output
python scripts/detect_churn_candidates.py \
    --input data/credit_utilization.csv \
    --output data/churn_candidates.json \
    --threshold 0.30
```

---

## Part 3 — Collaboration & Data as a Product (20%)

### Scenario A — Ambiguous Business Demand

> *"I need a dashboard to track partner space performance. Can you build it by next week?"*

**My response to the Head of Operations:**

"Sure, I can definitely help with that. Before I start building, I'd like to spend 30 minutes with you to make sure the dashboard actually answers the questions you're asking every day — otherwise we risk building something that looks nice but doesn't drive decisions. Here's what I need to understand:"

**Questions I would ask:**

1. **Who is the audience?** Is this just for you, or will regional managers and space partners also access it? This changes the level of detail and the need for row-level security.

2. **What decisions does it drive?** Are you deciding which spaces to promote, which to deprioritize, or which to renegotiate terms with? The decision context determines which metrics matter most.

3. **What does "performance" mean to you?** Is it occupancy? Revenue? Cancellation rate? User satisfaction? All of the above? I'd rather nail 5 metrics that you actually check daily than build 30 that nobody looks at.

4. **Time horizon?** Do you need real-time (today's bookings) or is a daily refresh at 7am sufficient? This has a significant impact on architecture and cost.

5. **Comparison baseline?** When you say a space is "performing well," compared to what? Month-over-month? Same tier average? Network average? This determines how I structure benchmarks.

6. **Filters?** Do you need to slice by city, tier, category, space group, time period? All of these are feasible but each adds development and testing time.

**Risks I would flag:**

- "By next week" is tight if we need data that doesn't exist yet in the semantic layer. I'd propose a phased delivery: v1 next week with the 5 most critical metrics using data we already have, then iterate.
- If the dashboard exposes individual space metrics externally to partners, we need to discuss data governance and access control — partner A should not see partner B's numbers.
- NPS data likely lives in a separate survey tool (Typeform, Delighted). If that's a required metric, we need to set up ingestion first.

**Proposed datasets:**

The `mart_space_performance` model already produces the core metrics for this dashboard. The metrics it covers:

| Metric | Description | Business Question |
|--------|-------------|-------------------|
| Occupancy rate | Completed bookings / (seats × workdays) | Is the space being fully utilized? |
| Cancellation rate | Cancelled / total bookings | Is demand real or inflated? |
| No-show rate | No-shows / total bookings | Are users reliable? |
| Completion rate | Completed / total bookings | Operational health signal |
| Revenue per space | Sum of credits_in_money | Which spaces generate most revenue? |
| Revenue per seat | Revenue / total_seats | Unit economics — normalize for size |
| Unique users | Distinct users per month | Breadth of demand |
| Unique companies | Distinct companies per month | Client diversification |
| Repeat user rate | Users with 2+ bookings / unique users | Loyalty signal |
| Avg session duration | Average check-in to check-out | Usage intensity |
| Platform mix | Web vs. mobile percentage | Channel adoption |
| Check-in distance | Avg km users travel to the space | Catchment area insight |

Additional models that would need to be created for a complete dashboard:

- `mart_space_ranking` — Composite scoring to rank spaces within their tier/city, enabling the Head of Operations to quickly identify top and bottom performers.
- `mart_space_trend` — Week-over-week and month-over-month deltas for key metrics, with sparkline-ready data for Power BI visuals.

**Data freshness guarantee:** The Airflow DAG would run `dbt build --select mart_space_performance+` daily at 06:00 UTC. Source freshness checks run every 6 hours. Power BI dataset refresh would be scheduled at 07:00 UTC, giving the dbt pipeline an hour of buffer.

### Scenario B — Data for Beyond BI (Product Feature)

**How the modeling changes:**

The current star schema is optimized for aggregation (SUM, COUNT, AVG across dimensions). A product recommendation feature needs individual-level, pre-computed features optimized for row-level lookup. Specifically:

1. **Feature tables (new layer).** I would create a `features/` directory within the dbt project containing models like:
   - `feature_user_space_affinity` — User × Space matrix with visit count, avg rating (if available), recency, and a computed affinity score. Grain: one row per user × space.
   - `feature_user_preferences` — Aggregated user preferences: preferred space_type, preferred tier, preferred city, avg booking time, preferred day_of_week. Grain: one row per user.
   - `feature_space_similarity` — Space × Space matrix based on shared attributes and co-visitation patterns. Grain: one row per space_pair.

2. **Denormalization.** Product APIs do not want to join 5 tables at query time. Feature tables are wide and self-contained. This is intentionally different from the normalized star schema.

3. **Serving layer.** dbt outputs Iceberg tables. For product consumption, a reverse ETL tool (or a simple Python sync job) would push the latest feature table into a low-latency store (DynamoDB for key-value lookups, or an ElastiCache/Redis layer for sub-10ms responses).

**Data contracts:**

Between the analytical layer and the product, I would define explicit contracts covering:

| Contract Element | Definition | Enforcement |
|-----------------|------------|-------------|
| **Schema** | Column names, types, and nullability are fixed. No column can be removed or renamed without a versioned migration. | dbt `contract: true` in model config + CI test that compares current schema against a pinned version. |
| **Freshness SLA** | Feature tables are refreshed daily by 07:00 UTC. If refresh fails, the product falls back to the previous version (Iceberg time-travel). | Airflow SLA alerting + Iceberg snapshot retention (7 days). |
| **Grain guarantee** | `feature_user_space_affinity` has exactly one row per active user × active space. No duplicates, no gaps. | `unique` test on the composite key + `dbt_expectations.expect_table_row_count_to_be_between` with min based on known user/space counts. |
| **Value ranges** | Affinity scores between 0.0 and 1.0. Coordinates within valid lat/long ranges. No negative credit values. | `dbt_expectations` range tests + custom singular tests. |
| **Backwards compatibility** | New columns can be added (additive change). Existing columns cannot be removed or have their type changed without incrementing the contract version and notifying the product team. | `on_schema_change: append_new_columns` in dbt config + PR review checklist. |

**Batch vs. Near Real-Time — Trade-offs:**

| Aspect | Batch (current) | Near Real-Time |
|--------|-----------------|----------------|
| **Architecture** | Airflow → dbt → Iceberg → reverse ETL | Segment → Kinesis/Kafka → Flink/Lambda → DynamoDB |
| **Latency** | T+1 (daily refresh) | Seconds to minutes |
| **Complexity** | Low — existing stack | High — new infrastructure, new failure modes |
| **Cost** | Low — Athena pay-per-query | Higher — streaming infrastructure is always-on |
| **Use case fit** | "Recommend spaces for planning next week" | "Recommend spaces right now based on my current location" |
| **Data quality** | High — full test suite runs on each refresh | Lower — tests run async, bad data can reach users before detection |

**My recommendation:** Start with batch. The recommendation feature in v1 is likely rule-based ("show spaces in user's preferred tier within 10km"), not a real-time ML model. Batch is sufficient, cheaper, and uses the existing stack. The analytical layer we're building today feeds it directly.

When the product team validates the feature with users and decides to invest in real-time personalization, we can evolve: Segment events flow into Kinesis, a lightweight Flink job computes real-time affinity updates, and the feature store becomes a hybrid (batch baseline + real-time overlay). The batch layer remains the source of truth; real-time only adjusts the edges.

---

## Part 4 — Bonus: CI/CD (10%)

### Pipeline Overview

```
┌──────────────────────────────────────────────────────────────────┐
│                    PULL REQUEST (ci.yml)                          │
│                                                                  │
│  1. Checkout                                                     │
│  2. Install dbt + sqlfluff                                       │
│  3. dbt deps                                                     │
│  4. dbt compile --target ci           (validates syntax)         │
│  5. sqlfluff lint models/              (SQL style, warn-only)    │
│  6. dbt build --select state:modified+ (only changed models)    │
│  7. dbt test --select state:modified+  (tests on changed)       │
│  8. dbt docs generate                  (catch doc errors)        │
│  9. Upload artifacts + comment PR with results                   │
└──────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────┐
│                    MERGE TO MAIN (cd.yml)                         │
│                                                                  │
│  1. Checkout                                                     │
│  2. Install dbt                                                  │
│  3. dbt deps                                                     │
│  4. Download previous prod manifest    (state comparison)        │
│  5. dbt snapshot                       (SCD Type 2 capture)      │
│  6. dbt build --target prod            (full build)              │
│  7. dbt source freshness               (validate ingestion)      │
│  8. Save manifest for next run                                   │
│  9. dbt docs generate                                            │
│ 10. On failure → create GitHub issue + alert                     │
└──────────────────────────────────────────────────────────────────┘
```

### Key Design Decisions

**State-based selection (`state:modified+`).** On PR, only models that changed (or depend on changed models) are built and tested. This keeps CI fast (2-5 minutes instead of 20+) and reduces Athena costs. The `+` suffix ensures downstream dependents are also tested.

**sqlfluff as warning, not blocker.** SQL linting is valuable for consistency but shouldn't block a PR over a formatting preference. Over time, the team can promote rules from warn to error as the codebase converges on a style.

**Snapshot runs before build in CD.** Snapshots must run first because `dim_spaces` (SCD Type 2) depends on `snap_spaces`. If the build ran first, the dimension would use stale snapshot data.

**Manifest persistence.** The production manifest is saved as a GitHub artifact after each successful deploy. This enables `state:modified` detection on the next PR and supports `--defer` mode (CI models can reference production tables they didn't build themselves).

**Failure handling.** A failed production deploy automatically creates a GitHub issue with the commit hash and a link to the failed run. This creates an auditable trail and ensures failures are triaged.

### What would I add with more time

- **Slim CI.** Use `dbt clone` to create ephemeral copies of unmodified production tables in a CI-specific schema, enabling full integration tests without the cost of rebuilding everything.
- **dbt Cloud webhooks.** If the team migrates to dbt Cloud, the CI/CD can be simplified to dbt Cloud's native PR environments with automatic schema isolation.
- **Pre-commit hooks.** Local sqlfluff + yamllint + dbt compile before commits reach the remote.

---

## Metrics Catalog

The project produces 50 metrics across 4 analytical marts. Here is the complete catalog:

### Credit Utilization (mart_credit_utilization)

| # | Metric | Formula | Business Purpose |
|---|--------|---------|-----------------|
| M01 | credits_consumed_total | SUM(credits_consumed) | Total credit spend by company |
| M02 | credits_available_total | monthly_credits × active_users | Theoretical monthly allowance |
| M03 | credit_utilization_rate | M01 / M02 | Core health indicator |
| M04 | credits_monetary_total | SUM(credits_in_money) | Revenue attribution |
| M05 | avg_credits_per_booking | M01 / booking_count | Booking intensity |
| M06 | booking_count | COUNT(*) | Volume indicator |
| M07 | active_users_count | COUNT(DISTINCT user_id) | Adoption breadth |
| M08 | overall_avg_utilization | AVG(M03) over month | Benchmark |
| M09 | utilization_vs_average | M03 - M08 | Above/below benchmark |
| M10 | utilization_percentile_rank | PERCENT_RANK() over month | Distribution position |

### Space Performance (mart_space_performance)

| # | Metric | Formula | Business Purpose |
|---|--------|---------|-----------------|
| M11 | total_bookings | COUNT(*) | Volume |
| M12 | completed_bookings | COUNT(outcome='completed') | Fulfilled demand |
| M13 | cancelled_bookings | COUNT(outcome='cancelled') | Lost demand |
| M14 | no_show_bookings | COUNT(outcome='no_show') | Unreliable demand |
| M15 | cancellation_rate | M13 / M11 | Demand quality |
| M16 | no_show_rate | M14 / M11 | User reliability |
| M17 | completion_rate | M12 / M11 | Operational health |
| M18 | unique_users | COUNT(DISTINCT user_id) | Demand breadth |
| M19 | unique_companies | COUNT(DISTINCT company_id) | Client diversification |
| M20 | total_credits_consumed | SUM(credits) | Consumption volume |
| M21 | total_revenue_brl | SUM(credits_in_money) | Revenue |
| M22 | avg_revenue_per_booking | M21 / M12 | Unit economics |
| M23 | avg_duration_minutes | AVG(duration) | Usage intensity |
| M24 | occupancy_rate | M12 / (seats × 22) | Capacity utilization |
| M25 | revenue_per_seat | M21 / total_seats | Normalized revenue |
| M26 | avg_check_in_distance_km | AVG(distance) | Catchment area |
| M27 | repeat_user_rate | repeat_users / M18 | Loyalty |
| M28 | peak_day_of_week | MODE(day_of_week) | Scheduling insight |
| M29 | platform_mix_web_pct | web_bookings / M11 | Channel adoption |
| M30 | platform_mix_mobile_pct | mobile_bookings / M11 | Channel adoption |

### Company Health (mart_company_health)

| # | Metric | Formula | Business Purpose |
|---|--------|---------|-----------------|
| M31 | days_since_last_booking | DATEDIFF(last_booking, now) | Recency |
| M32 | bookings_last_90d | COUNT(last 90 days) | Frequency |
| M33 | total_credits_consumed_90d | SUM(credits, last 90d) | Monetary |
| M34 | rfm_recency_score | NTILE(5) on recency | RFM component |
| M35 | rfm_frequency_score | NTILE(5) on frequency | RFM component |
| M36 | rfm_monetary_score | NTILE(5) on monetary | RFM component |
| M37 | rfm_segment | Rule-based classification | Customer segmentation |
| M38 | booking_trend_pct | MoM change % | Momentum indicator |
| M39 | utilization_trend_pct | MoM utilization change % | Adoption trajectory |
| M40 | active_user_ratio | Booked users / registered | Internal adoption |
| M41 | churn_risk_score | Composite 0-100 | Churn prediction |
| M42 | churn_risk_tier | Score-based tier | Actionable classification |
| M43 | distinct_space_types_used | COUNT(DISTINCT type) | Product diversity |
| M44 | distinct_cities_used | COUNT(DISTINCT city) | Geographic expansion |
| M45 | avg_booking_frequency_days | AVG(days between bookings) | Cadence |
| M46 | weekend_booking_pct | Weekend bookings / total | Usage pattern |
| M47 | meeting_room_pct | Meeting room / total | Product mix |
| M48 | plan_upgrade_signal | Utilization > 85% for 2+ months | Upsell opportunity |
| M49 | expansion_signal | Multi-city or multi-type | Growth signal |
| M50 | nps_proxy_repeat_rate | 3+ visits same space / all | Satisfaction proxy |

### Cohort Retention (mart_cohort_retention)

| # | Metric | Formula | Business Purpose |
|---|--------|---------|-----------------|
| — | cohort_size | COUNT(DISTINCT company) at signup | Cohort base |
| — | retained_companies | COUNT(DISTINCT company) at month N | Retention count |
| — | retention_rate | retained / cohort_size | Retention curve |

---

## AI Usage Disclosure

This project was developed with the assistance of **Claude (Anthropic)**, used as an AI pair-programming partner throughout the process.

### How AI was used

| Phase | AI Role | My Role |
|-------|---------|---------|
| **Project scaffolding** | Generated the initial directory structure and boilerplate configs. | Reviewed and adjusted naming conventions, layer strategy, and Athena/Iceberg-specific settings. |
| **Dimensional modeling** | Assisted in drafting the star schema, SCD justifications, and Mermaid diagram. | Defined the grain, selected SCD types, and made all trade-off decisions based on domain understanding. |
| **dbt models** | Generated initial SQL for staging and core models. | Reviewed every model for correctness: validated the SCD Type 2 join pattern in fact_bookings, ensured incremental logic uses updated_at correctly, confirmed Athena/Trino SQL dialect compatibility. |
| **Tests** | Proposed test coverage and wrote initial test SQL. | Selected which business rules to test, defined severity levels, and added dbt_expectations tests based on expected data distributions. |
| **Macros** | Generated safe_divide and utility macros. | Validated the null-handling behavior and added the generate_schema_name macro for clean prod schemas. |
| **Analytics marts** | Assisted with metric calculations and window functions. | Defined all 50 metrics, chose the RFM scoring methodology, designed the churn risk composite score, and validated the credit utilization proxy. |
| **Python script** | Generated the initial script structure. | Reviewed the risk tier logic, added the JSON payload structure for CRM compatibility, and validated the simulated data. |
| **README** | Assisted in structuring and drafting the documentation. | Wrote all the architectural rationale, trade-off analysis, stakeholder communication sections, and data contract definitions from my own experience. |
| **CI/CD** | Generated the GitHub Actions workflows. | Defined the pipeline stages, chose state-based selection strategy, and added the manifest persistence pattern. |

### What I would change or improve

1. **The repeat user calculation in `mart_space_performance`** uses a correlated subquery that would be inefficient at scale. I would refactor it into a CTE with a pre-aggregated user-level booking count, then join back. The AI-generated version works but doesn't optimize for Athena's query execution model.

2. **The `mart_company_health` RFM model** uses `current_date` references that make it non-idempotent — running it twice on different days produces different results. In production, I would pass the snapshot date as a dbt variable (`var('snapshot_date')`) set by Airflow, ensuring reproducibility.

3. **The CI workflow** uses `--defer` with `--state ./target`, which assumes the target directory has a valid manifest. On first run or after a cache miss, this would fail. I would add a fallback step that runs without `--defer` if the manifest is unavailable.

4. **Testing depth** could be improved with dbt_audit_helper for comparing model outputs between development and production (column-level and row-level diffs), which is especially useful during refactors.

---

## How to Run

### Prerequisites

- Python 3.11+
- dbt-core 1.8.x
- dbt-athena-community 1.8.x
- AWS credentials configured for Athena access

### Setup

```bash
# Clone the repository
git clone https://github.com/<your-user>/woba-analytics.git
cd woba-analytics

# Install dbt
pip install dbt-core==1.8.* dbt-athena-community==1.8.*

# Install dbt packages
dbt deps

# Validate the project compiles
dbt compile

# Run the full pipeline
dbt build

# Run tests only
dbt test

# Check source freshness
dbt source freshness

# Generate documentation
dbt docs generate
dbt docs serve
```

### Python Pipeline

```bash
# Install Python dependencies
pip install pandas

# Run churn detection with simulated data
python scripts/detect_churn_candidates.py

# Run with custom input
python scripts/detect_churn_candidates.py \
    --input data/credit_utilization.csv \
    --output data/churn_candidates.json \
    --threshold 0.30 \
    --format json
```

---

*Built with care for the Woba Analytics Engineering team.*
