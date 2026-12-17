with source as (

    select * from {{ ref('src_opportunity_stage_history') }}

),

renamed as (

    select
        cast(stage_event_id as integer) as stage_event_id,
        trim(cast(opportunity_id as varchar)) as opportunity_id,
        trim(cast(stage_name as varchar)) as stage_name,
        cast(changed_at as timestamp) as changed_at
    from source

)

select * from renamed
