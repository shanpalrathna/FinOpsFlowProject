{{ config(materialized='table') }}

SELECT
    ProviderName,
    ServiceCategory,
    BillingCurrency,

    COUNT(*) AS total_records,
    COUNT(DISTINCT ResourceId) AS unique_resources,

    SUM(BilledCost) AS total_billed_cost,
    SUM(EffectiveCost) AS total_effective_cost,
    SUM(ContractedCost) AS total_contracted_cost

FROM {{ source('finops_raw', 'focus_billing') }}

GROUP BY
    ProviderName,
    ServiceCategory,
    BillingCurrency