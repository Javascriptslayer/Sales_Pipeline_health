with source as (

    select * from {{ ref('src_sales_people') }}

),

renamed as (

    select
        trim(cast(employee_id as varchar)) as employee_id,
        trim(cast(employee_name as varchar)) as employee_name,
        trim(cast(role as varchar)) as role,
        trim(cast(team_lead as varchar)) as team_lead,
        cast(is_active as boolean) as is_active
    from source

)

select * from renamed
