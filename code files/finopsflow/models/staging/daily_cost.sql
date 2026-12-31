
{{ config(materialized='table') }}

SELECT
    CAST(ChargePeriodStart AS DATE) AS usage_date,
    ProviderName,
    BillingCurrency,

    COUNT(*) AS total_records,
    COUNT(DISTINCT ResourceId) AS unique_resources,

    SUM(EffectiveCost) AS total_effective_cost,
    SUM(BilledCost) AS total_billed_cost,
    SUM(ContractedCost) AS total_contracted_cost

FROM {{ source('finops_raw', 'focus_billing') }}

GROUP BY
    CAST(ChargePeriodStart AS DATE),
    ProviderName,
    BillingCurrency
