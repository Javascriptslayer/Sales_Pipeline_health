# Sales Pipeline Follow-up Dashboard (`sales_pipeline_health`)

Governed **dbt Core (v1.12.8) + DuckDB** analytics engineering project built to help Sales Operations monitor active pipeline health, identify stage bottlenecks, and prioritize daily opportunity follow-ups.

![dbt Lineage Graph](./dbt_lineage_graph.png)

## Project Structure

- `seeds/` — 4 raw CRM source extracts (`src_crm_opportunities`, `src_crm_tasks`, `src_opportunity_stage_history`, `src_sales_people`)
- `models/staging/` — 4 cleaned staging views + YAML docs & data-quality tests (`_staging__models.yml`)
- `models/intermediate/` — `int_opportunity_latest_stage` (deterministic tie-breaking + pipeline categorization) and `int_opportunity_task_metrics` (open/overdue counts + task activity fallback)
- `models/marts/` —
  - `fct_sales_pipeline_health` (1 row per opportunity mart)
  - `metricflow_time_spine` (daily calendar spine)
  - `_marts__models.yml` (dbt 1.12 Semantic Layer `sem_sales_pipeline_health` + 5 governed metrics)
  - `_marts__exposures.yml` (`sales_pipeline_follow_up_dashboard` exposure)
- `tests/` — 4 custom singular SQL tests enforcing grain parity and business-logic invariants
- `dashboard.html` — Lightweight one-page executive dashboard (with 1-click PDF export)
- `SUBMISSION_SUMMARY.md` — Full technical write-up covering model design, assumptions, validation results, and recommended follow-up work

## Quick Start

```bash
dbt seed --profiles-dir .
dbt build --profiles-dir .
dbt docs generate --static --profiles-dir .
```

## Key Metrics (`reporting_date = 2026-08-20`)

| Metric | Value |
|---|---|
| Eligible Active Pipeline Amount | $1,070,000 (10 opps) |
| Stale Pipeline Amount (>14d) | $739,000 |
| Stale Opportunity Count | 6 |
| Stale Pipeline Rate | 69.1% |
| Pipeline Requiring Follow-up Amount | $849,000 (79.3%, 7 opps) |

See [SUBMISSION_SUMMARY.md](./SUBMISSION_SUMMARY.md) for complete documentation and validation outputs.
