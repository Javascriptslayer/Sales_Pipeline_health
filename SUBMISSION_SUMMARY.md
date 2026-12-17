# Sales Pipeline Follow-up Dashboard — Technical Exercise Summary

## 1. Model Design & Final Grain

The dbt project (`sales_pipeline_health`, built on **dbt Core 1.12.8** + **DuckDB 1.11.1**) follows a clean three-layer architecture:

- **Seeds (`seeds/`):** Raw CSV extracts loaded via `dbt seed`:
  - `src_crm_opportunities` (20 rows)
  - `src_crm_tasks` (28 rows)
  - `src_opportunity_stage_history` (41 rows)
  - `src_sales_people` (13 rows)
- **Staging (`models/staging/`, materialized as `view`):**
  - `stg_crm_opportunities`, `stg_crm_tasks`, `stg_opportunity_stage_history`, `stg_sales_people`
  - Standardizes column types (`decimal(18, 2)`, `timestamp`, `date`, `boolean`, `integer`), trims string keys, and normalizes blank `opportunity_id` values to `NULL` while retaining all raw records for upstream data-quality visibility.
- **Intermediate (`models/intermediate/`, materialized as `view`):**
  - `int_opportunity_latest_stage`: Resolves each opportunity's latest stage using `ROW_NUMBER() OVER (PARTITION BY opportunity_id ORDER BY changed_at DESC, stage_event_id DESC) = 1` and derives `pipeline_category`.
  - `int_opportunity_task_metrics`: Filters out orphan tasks (`opportunity_id IS NULL`), calculates `open_task_count` and `overdue_task_count`, and resolves `latest_task_activity_at` (`COALESCE(MAX(completed_at), MAX(created_at))`).
- **Marts (`models/marts/`, materialized as `table`):**
  - `fct_sales_pipeline_health`: **Final grain = 1 row per opportunity (20 rows).** Left-joins owner details, latest stage, and task metrics onto `stg_crm_opportunities`, and computes `days_in_current_stage`, `days_since_last_task_activity`, `is_eligible_active_opportunity`, `is_stale`, `has_recent_follow_up`, `requires_follow_up`, and a human-readable `follow_up_reason` column.
  - `metricflow_time_spine`: Daily calendar spine (`2025-01-01` to `2027-01-01`) configured with dbt 1.12 `time_spine:` YAML for Semantic Layer compliance.
- **Semantic Model, Metrics & Exposure (`models/marts/_marts__models.yml`, `_marts__exposures.yml`):**
  - Configured using the **dbt 1.12 inline semantic-layer specification** (`semantic_model: enabled: true`, primary entity `opportunity`, default time dimension `created_date`, and categorical dimensions for `team_lead`, `owner_name`, `owner_role`, `pipeline_category`, `latest_stage`, eligibility, and follow-up flags).
  - Defined 5 governed metrics: `eligible_active_pipeline_amount`, `stale_pipeline_amount`, `stale_opportunity_count`, `stale_pipeline_rate`, and `pipeline_requiring_follow_up_amount` (selected task/follow-up metric).
  - Documented dashboard lineage via exposure `sales_pipeline_follow_up_dashboard` depending on `fct_sales_pipeline_health` and all 5 metrics.

---

## 2. Notable Assumptions & Edge-Case Handling

1. **Reporting date (`2026-08-20`):** Parameterized via `var('reporting_date', '2026-08-20')` in `dbt_project.yml` to match the latest observed event timestamp in the dataset (`T020` completed `2026-08-20 10:30:00`, with upcoming due dates through `2026-08-25`). Using a parameterized date instead of `current_date` ensures deterministic, reproducible results.
2. **Date-level day differences:** `days_in_current_stage` and `days_since_last_task_activity` use calendar-day differences against `reporting_date`. Stale uses strictly `> 14` days (`OPP-011` at exactly 14 days is not stale), while recent follow-up uses `<= 14` days (`OPP-004` at 14 days counts as recent).
3. **Same-timestamp stage tie-breaking:** `OPP-020` has two stage events at `2026-08-04 09:30:00` (`1040` Proposal, `1041` Negotiation). Ordering by `changed_at DESC, stage_event_id DESC` deterministically selects `Negotiation`.
4. **Unmapped stage handling:** `OPP-019` has latest stage `Discovery`, which is not in the defined active stages (`New`, `Qualified`, `Proposal`, `Negotiation`) and is therefore mapped to `unknown` (and excluded from eligible active pipeline).
5. **Completed-task priority with creation-date fallback:** Per specification, if an opportunity has at least one completed task (e.g., `OPP-011` with `T028` completed `2026-07-16`), `latest_task_activity_at` uses `MAX(completed_at)` rather than a newer open task's creation date (`T014`). Fallback to `MAX(created_at)` applies only when zero completed tasks exist (`OPP-004`, `OPP-006`, `OPP-020`).
6. **Preserving source anomalies without breaking grain:**
   - All 20 opportunities are retained in `fct_sales_pipeline_health`; test records (`OPP-015`), inactive owners (`OPP-007`, `OPP-012`), missing owners (`OPP-013` / `E404`), and non-sales roles (`OPP-008` SDR, `OPP-009` AE) are flagged `is_eligible_active_opportunity = false`.
   - `OPP-010`'s missing `amount` is preserved as `NULL` rather than fabricated as `0`; SQL `SUM()` aggregates safely.
   - Orphan tasks (`T025`, `T026` with `opportunity_id IS NULL`) are excluded from opportunity task aggregations.
   - All three upstream source issues are monitored with `severity: warn` tests in staging so they remain visible in every test run without blocking builds.

---

## 3. Validation Performed

| Command | Result | Summary |
|---|---|---|
| `dbt --version` | Success | `dbt-core 1.12.8`, `dbt-duckdb 1.11.1` |
| `dbt seed` | `PASS=4 WARN=0 ERROR=0` (3.45s) | Loaded 20 opportunities, 28 tasks, 41 stage events, 13 sales people |
| `dbt run` | `PASS=7 WARN=0 ERROR=0` (0.91s) | Built 6 views + 1 mart table (`fct_sales_pipeline_health`) |
| `dbt test` | `PASS=54 WARN=3 ERROR=0` (2.80s) | All 54 core schema & custom SQL tests passed; 3 expected `warn` source checks triggered |
| `dbt build` | `PASS=68 WARN=3 ERROR=0 NO-OP=1 TOTAL=72` (3.71s) | End-to-end build covering 4 seeds, 6 views, 2 tables (mart + time spine), 59 data tests, and 1 exposure; generated `target/manifest.json` and `target/semantic_manifest.json` |
| `dbt docs generate` | Success | Found 4 seeds, 8 models, 59 data tests, 1 exposure, 5 metrics, 1 semantic model; catalog written to `target/catalog.json` |

**Expected staging `WARN=3` data-quality alerts (intentionally preserved):**
1. `not_null_stg_crm_opportunities_amount` — 1 row (`OPP-010`)
2. `not_null_stg_crm_tasks_opportunity_id` — 2 rows (`T025`, `T026`)
3. `relationships_stg_crm_opportunities_owner_id__employee_id__ref_stg_sales_people_` — 1 row (`OPP-013` referencing unknown owner `E404`)

**Custom singular business-logic tests (`tests/`, all passed):**
- `assert_fct_pipeline_grain_matches_opportunities.sql` (exact 20-row parity with source opportunities)
- `assert_stale_implies_eligible.sql`
- `assert_requires_follow_up_implies_eligible.sql`
- `assert_overdue_le_open_tasks.sql`

---

## 4. Key Pipeline Metrics & Dashboard



- **Eligible Active Pipeline Amount:** `$1,070,000` (10 opportunities; 1 missing amount)
- **Stale Pipeline Amount:** `$739,000` (6 opportunities)
- **Stale Opportunity Count:** `6`
- **Stale Pipeline Rate:** `69.1%`
- **Pipeline Requiring Follow-up Amount:** `$849,000` (`79.3%` of eligible pipeline across 7 opportunities)

---

## 5. Limitations & Recommended Follow-up Work

1. **Dynamic reporting date & historical snapshots:** In production, pass `reporting_date` dynamically from an orchestrator (defaulting to current UTC/business date) and add a daily dbt snapshot of `fct_sales_pipeline_health` to trend stale-pipeline rate week-over-week.
2. **CRM upstream governance:** Add CRM validation rules to (a) auto-reassign opportunities when an owner becomes inactive or missing (`$232k` currently excluded), (b) require deal `amount` once an opportunity reaches `Qualified` (`OPP-010`), (c) enforce governed stage picklist values (`Discovery` on `OPP-019` = `$132k`), and (d) require `opportunity_id` on sales follow-up tasks (`T025`/`T026`).
3. **Live Semantic Layer BI integration:** Connect the production BI tool directly to the dbt Semantic Layer / MetricFlow API so team-lead and executive dashboards query the governed metrics live rather than from a static snapshot.
4. **Currency & timezone standardization:** Explicitly store currency codes and normalize all CRM timestamps to UTC before calculating day boundaries in multi-region deployments.
