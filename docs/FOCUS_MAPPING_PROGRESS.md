# FOCUS 1.0 – Preliminary Provider Mapping Review

**Project:** FinOpsFlow – Cloud Cost Intelligence & Unit Economics Engine  
**Phase:** Week 2 – FOCUS Normalization  
**Status:** Initial mapping analysis – In Progress

## 1. Objective

The objective of this analysis is to identify how provider-specific AWS and Azure billing fields can be mapped to the standardized FOCUS 1.0 schema.

AWS Legacy CUR and Azure billing datasets use different column names, structures, and data representations. A common schema is required to support unified cost analysis and downstream SQL transformations.

This document records the initial mapping investigation and identifies fields requiring further validation.

## 2. Source Datasets

### AWS

- Source: Synthetic AWS Legacy CUR-style billing dataset.
- Record count: 100,000.
- Column count: 46.
- Cost source field: `lineItem/UnblendedCost`.
- Currency field: `lineItem/CurrencyCode`.
- Account field: `lineItem/UsageAccountId`.
- Resource field: `lineItem/ResourceId`.
- Dataset is synthetic and intended for development and testing.

### Azure

- Source: Azure Cost Management actual-cost dataset.
- File: `EA-Cost-Actual.csv`.
- Record count: 135,253.
- Column count: 55.
- Cost source field: `CostInBillingCurrency`.
- Currency field: `BillingCurrencyCode`.
- Account field: `SubscriptionId`.
- Resource field: `ResourceId`.

### Reference Dataset

- File: `EA-Cost-FOCUS_1.0.csv`.
- Contains 96 columns.
- Used as a reference for understanding the expected Azure FOCUS structure.
- It is not being treated as a replacement for independently transforming the raw Azure data.

## 3. Initial Mapping Observations

| FOCUS Field | AWS Source | Azure Source | Initial Assessment |
|---|---|---|---|
| BillingAccountId | bill/PayerAccountId | BillingAccountId | Candidate direct mapping |
| BillingCurrency | lineItem/CurrencyCode | BillingCurrencyCode | Candidate direct mapping |
| ResourceId | lineItem/ResourceId | ResourceId | Candidate direct mapping |
| SubAccountId | lineItem/UsageAccountId | SubscriptionId | Candidate direct mapping |
| SubAccountName | Requires investigation | SubscriptionName | Partial availability |
| Tags | resourceTags/* | Tags | Requires common tag structure |
| BilledCost | lineItem/UnblendedCost | CostInBillingCurrency | Requires semantic validation |
| EffectiveCost | Requires cost treatment logic | Requires cost treatment logic | Not assumed equivalent to BilledCost |
| ServiceName | product/ProductName | Requires validation | Candidate mapping |
| ServiceCategory | product/productFamily | ConsumedService | Requires normalization |
| RegionId | product/region | ResourceLocation | Candidate mapping |
| RegionName | product/region | ResourceLocation | Requires standardized naming |
| PricingUnit | pricing/unit | UnitOfMeasure | Requires unit validation |

## 4. Mapping Issues Identified

### Cost Fields

BilledCost and EffectiveCost must be treated as distinct concepts.

The source cost fields need to be examined against the FOCUS definitions and the project's specified mapping requirement before the final transformation is implemented.

### Geographic Fields

AWS AvailabilityZone should not be used as a direct replacement for RegionId or RegionName.

The AWS product/region field is a more appropriate starting point for regional information.

Azure ResourceLocation also requires standardization.

### Resource and Service Fields

ResourceType cannot reliably be inferred by combining MeterCategory, ProductName, and other fields without establishing clear transformation rules.

ServiceName and ServiceCategory must be mapped according to their meanings rather than simply matching similar column names.

### Pricing Fields

ListCost, ListUnitPrice, ContractedCost, and ContractedUnitPrice require further investigation.

Unavailable pricing information must not be replaced with fabricated values.

### Account and Provider Fields

BillingAccountName, ProviderName, PublisherName, InvoiceIssuerName, and SubAccountType require individual semantic checks.

Fields with similar-looking values must not be assumed to represent the same business concept.

## 5. Initial Data Quality Considerations

- Preserve missing values where the source does not provide an applicable value.
- Do not automatically replace missing cost or pricing values with zero.
- Preserve negative cost records such as credits and refunds.
- Standardize date and timestamp fields carefully.
- Preserve account identifiers as strings.
- Normalize provider-specific tags into a consistent structure.
- Retain the original provider identity in the standardized output.
- Record derived values and their transformation logic.

## 6. Current Limitations

This is an initial mapping investigation based on the available source fields and a subset of FOCUS columns.

The complete 96-column Azure reference schema still needs to be inspected.

Some AWS and Azure fields require additional investigation before their mappings can be finalized.

No final claim of complete FOCUS compliance is being made at this stage.

## 7. Next Steps

1. Inspect the complete Azure FOCUS reference schema.
2. Compare the reference columns against the raw Azure billing dataset.
3. Inspect the downloaded AWS FOCUS reference dataset.
4. Compare AWS reference fields against the synthetic AWS Legacy CUR dataset.
5. Complete the provider-to-FOCUS mapping matrix.
6. Define transformations for derived and unavailable fields.
7. Implement AWS and Azure normalization independently.
8. Validate both outputs against the common FOCUS schema.

**Conclusion:** The initial mapping investigation establishes a foundation for Week 2 normalization. Further schema inspection and semantic validation are required before implementing the final transformation pipeline.