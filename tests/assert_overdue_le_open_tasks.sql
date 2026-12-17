-- Overdue tasks are a subset of open tasks, and counts must never be negative
select
    opportunity_id,
    open_task_count,
    overdue_task_count
from {{ ref('fct_sales_pipeline_health') }}
where overdue_task_count > open_task_count
   or open_task_count < 0
   or overdue_task_count < 0
