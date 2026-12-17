-- An opportunity can only be marked stale if it is an eligible active opportunity
select
    opportunity_id,
    is_eligible_active_opportunity,
    is_stale
from {{ ref('fct_sales_pipeline_health') }}
where is_stale = true
  and is_eligible_active_opportunity = false
