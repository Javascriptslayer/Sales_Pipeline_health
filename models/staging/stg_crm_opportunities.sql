with source as (

    select * from {{ ref('src_crm_opportunities') }}

),

renamed as (

    select
        trim(cast(opportunity_id as varchar)) as opportunity_id,
        trim(cast(opportunity_name as varchar)) as opportunity_name,
        trim(cast(owner_id as varchar)) as owner_id,
        cast(amount as decimal(18, 2)) as amount,
        cast(created_at as timestamp) as created_at,
        cast(is_test_record as boolean) as is_test_record
    from source

)

select * from renamed
