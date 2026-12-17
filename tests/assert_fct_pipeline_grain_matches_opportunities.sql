-- Ensure fct_sales_pipeline_health preserves exact 1-row-per-opportunity grain
with opp_count as (
    select count(*) as cnt from {{ ref('stg_crm_opportunities') }}
),
mart_count as (
    select count(*) as cnt from {{ ref('fct_sales_pipeline_health') }}
)
select
    opp_count.cnt as source_opportunity_count,
    mart_count.cnt as mart_row_count
from opp_count
cross join mart_count
where opp_count.cnt != mart_count.cnt
