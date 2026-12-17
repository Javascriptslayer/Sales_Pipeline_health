with source as (

    select * from {{ ref('src_crm_tasks') }}

),

renamed as (

    select
        trim(cast(task_id as varchar)) as task_id,
        nullif(trim(cast(opportunity_id as varchar)), '') as opportunity_id,
        trim(cast(task_status as varchar)) as task_status,
        cast(created_at as timestamp) as created_at,
        cast(due_date as date) as due_date,
        cast(completed_at as timestamp) as completed_at
    from source

)

select * from renamed
