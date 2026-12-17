-- An opportunity can only require follow-up if it is an eligible active opportunity
select
    opportunity_id,
    is_eligible_active_opportunity,
    requires_follow_up
from {{ ref('fct_sales_pipeline_health') }}
where requires_follow_up = true
  and is_eligible_active_opportunity = false
