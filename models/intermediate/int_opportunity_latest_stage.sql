with stage_history as (

    select * from {{ ref('stg_opportunity_stage_history') }}

),

ranked_stages as (

    select
        opportunity_id,
        stage_name as latest_stage,
        changed_at as latest_stage_changed_at,
        row_number() over (
            partition by opportunity_id
            order by changed_at desc, stage_event_id desc
        ) as stage_rank
    from stage_history

),

latest_stage as (

    select
        opportunity_id,
        latest_stage,
        latest_stage_changed_at,
        case
            when latest_stage in ('New', 'Qualified', 'Proposal', 'Negotiation') then 'active'
            when latest_stage = 'On Hold' then 'on_hold'
            when latest_stage = 'Closed Won' then 'won'
            when latest_stage = 'Closed Lost' then 'lost'
            else 'unknown'
        end as pipeline_category
    from ranked_stages
    where stage_rank = 1

)

select * from latest_stage
