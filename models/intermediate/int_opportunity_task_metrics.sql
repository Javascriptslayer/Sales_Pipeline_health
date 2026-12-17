with tasks as (

    select * from {{ ref('stg_crm_tasks') }}
    where opportunity_id is not null

),

aggregated as (

    select
        opportunity_id,
        cast(
            count(case when task_status != 'Completed' then 1 end)
            as integer
        ) as open_task_count,
        cast(
            count(
                case
                    when task_status != 'Completed'
                        and due_date is not null
                        and due_date < cast('{{ var("reporting_date") }}' as date)
                    then 1
                end
            )
            as integer
        ) as overdue_task_count,
        max(
            case when task_status = 'Completed' then completed_at end
        ) as latest_completed_task_at,
        max(created_at) as latest_created_task_at,
        coalesce(
            max(case when task_status = 'Completed' then completed_at end),
            max(created_at)
        ) as latest_task_activity_at
    from tasks
    group by opportunity_id

)

select * from aggregated
