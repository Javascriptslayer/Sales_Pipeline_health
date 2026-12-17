with opportunities as (

    select * from {{ ref('stg_crm_opportunities') }}

),

sales_people as (

    select * from {{ ref('stg_sales_people') }}

),

latest_stages as (

    select * from {{ ref('int_opportunity_latest_stage') }}

),

task_metrics as (

    select * from {{ ref('int_opportunity_task_metrics') }}

),

joined as (

    select
        o.opportunity_id,
        o.opportunity_name,
        o.owner_id,
        p.employee_name as owner_name,
        p.role as owner_role,
        coalesce(p.is_active, false) as owner_is_active,
        p.team_lead,
        o.amount,
        o.created_at,
        cast(o.created_at as date) as created_date,
        o.is_test_record,
        s.latest_stage,
        coalesce(s.pipeline_category, 'unknown') as pipeline_category,
        s.latest_stage_changed_at,
        cast('{{ var("reporting_date") }}' as date) as reporting_date,
        case
            when s.latest_stage_changed_at is not null
            then cast(
                date_diff(
                    'day',
                    cast(s.latest_stage_changed_at as date),
                    cast('{{ var("reporting_date") }}' as date)
                )
                as integer
            )
        end as days_in_current_stage,
        coalesce(t.open_task_count, 0) as open_task_count,
        coalesce(t.overdue_task_count, 0) as overdue_task_count,
        t.latest_completed_task_at,
        t.latest_created_task_at,
        t.latest_task_activity_at,
        case
            when t.latest_task_activity_at is not null
            then cast(
                date_diff(
                    'day',
                    cast(t.latest_task_activity_at as date),
                    cast('{{ var("reporting_date") }}' as date)
                )
                as integer
            )
        end as days_since_last_task_activity
    from opportunities as o
    left join sales_people as p
        on o.owner_id = p.employee_id
    left join latest_stages as s
        on o.opportunity_id = s.opportunity_id
    left join task_metrics as t
        on o.opportunity_id = t.opportunity_id

),

with_flags as (

    select
        *,
        (
            not is_test_record
            and owner_is_active
            and owner_role in ('Sales Representative', 'Sales Manager')
            and pipeline_category = 'active'
        ) as is_eligible_active_opportunity,
        (
            overdue_task_count > 0
        ) as has_overdue_task,
        (
            latest_task_activity_at is not null
            and days_since_last_task_activity <= 14
        ) as has_recent_follow_up
    from joined

),

final as (

    select
        opportunity_id,
        opportunity_name,
        owner_id,
        owner_name,
        owner_role,
        owner_is_active,
        team_lead,
        amount,
        created_at,
        created_date,
        is_test_record,
        latest_stage,
        pipeline_category,
        latest_stage_changed_at,
        reporting_date,
        days_in_current_stage,
        is_eligible_active_opportunity,
        (
            is_eligible_active_opportunity
            and days_in_current_stage > 14
        ) as is_stale,
        open_task_count,
        overdue_task_count,
        has_overdue_task,
        latest_task_activity_at,
        days_since_last_task_activity,
        has_recent_follow_up,
        (
            is_eligible_active_opportunity
            and (
                days_in_current_stage > 14
                or overdue_task_count > 0
                or not has_recent_follow_up
            )
        ) as requires_follow_up,
        case
            when is_eligible_active_opportunity
                and (
                    days_in_current_stage > 14
                    or overdue_task_count > 0
                    or not has_recent_follow_up
                )
            then concat_ws(
                '; ',
                case when days_in_current_stage > 14 then 'Stale (>14d)' end,
                case when overdue_task_count > 0 then 'Overdue Task' end,
                case when not has_recent_follow_up then 'No Recent Follow-up' end
            )
        end as follow_up_reason
    from with_flags

)

select * from final
