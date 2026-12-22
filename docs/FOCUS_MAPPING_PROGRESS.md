# FOCUS 1.0 – Provider Mapping Progress

**Project:** FinOpsFlow – Cloud Cost Intelligence & Unit Economics Engine  
**Phase:** Week 2 – FOCUS Normalization  
**Status:** Mapping Investigation – In Progress  
**Last Updated:** 19 December 2026

---

## 1. Objective

The objective of this work is to normalize provider-specific AWS and Azure billing data into a common FOCUS 1.0 schema.

AWS Legacy Cost and Usage Reports (CUR) and Azure Cost Management billing datasets use different field names, structures, pricing conventions, and representations of cost.

This document tracks the source-to-FOCUS mapping investigation, observed data relationships, unresolved questions, and implementation decisions.

The aim is to establish a validated mapping specification before building the normalization pipeline.

## 2. Source Datasets

### AWS Original Dataset

- Source: Synthetic AWS Legacy CUR-style billing dataset.
- Records: 100,000.
- Columns: 46.
- Main cost candidate: `lineItem/UnblendedCost`.
- Currency: `lineItem/CurrencyCode`.
- Payer account: `bill/PayerAccountId`.
- Usage account: `lineItem/UsageAccountId`.
- Resource: `lineItem/ResourceId`.
- Dataset is synthetic and intended for development and testing.
- It does not contain all commitment and amortization information needed for a complete real-world EffectiveCost calculation.

### AWS FOCUS Reference Dataset

- Records: 100,000.
- Columns: 44.
- Downloaded standardized AWS FOCUS sample.
- It is a separate dataset from the synthetic AWS CUR dataset.
- It can support schema inspection and semantic investigation.
- It must not be treated as a row-level transformation output of the synthetic AWS CUR.

### Azure Original Dataset

- Source: Azure Cost Management actual-cost dataset.
- File: `EA-Cost-Actual.csv`.
- Records: 135,253.
- Columns: 55.
- Cost source: `CostInBillingCurrency`.
- Currency: `BillingCurrencyCode`.
- Billing account: `BillingAccountId`.
- Subscription: `SubscriptionId`.
- Resource: `ResourceId`.

### Azure FOCUS Reference Dataset

- File: `EA-Cost-FOCUS_1.0.csv`.
- Records: 135,272.
- Columns: 96.
- Used as a reference for inspecting the expected Azure FOCUS structure and provider-specific extensions.
- It is not a replacement for independently transforming the original Azure data.

## 3. Initial Mapping Decisions

| FOCUS Field | AWS Source Candidate | Azure Source Candidate | Status |
|---|---|---|---|
| BillingAccountId | bill/PayerAccountId | BillingAccountId | Strong candidate |
| BillingCurrency | lineItem/CurrencyCode | BillingCurrencyCode | Direct candidate |
| SubAccountId | lineItem/UsageAccountId | SubscriptionId | Direct candidate |
| SubAccountName | Unavailable in current source | SubscriptionName | Partial availability |
| ResourceId | lineItem/ResourceId | ResourceId | Direct candidate |
| Tags | resourceTags/* | Tags | Requires normalization |
| BilledCost | lineItem/UnblendedCost | CostInBillingCurrency | Requires final semantic validation |
| EffectiveCost | Requires cost treatment logic | Requires validation | Derived / conditional |
| ContractedCost | Requires pricing calculation | Requires pricing calculation | Derived |
| ContractedUnitPrice | lineItem/UnblendedRate candidate | UnitPrice candidate | Requires validation |
| ListCost | Pricing information required | Pricing information required | Derived |
| ListUnitPrice | pricing/publicOnDemandRate candidate | Requires validation | Requires validation |
| ConsumedQuantity | lineItem/UsageAmount | Quantity | Direct candidate |
| ConsumedUnit | Requires unit validation | UnitOfMeasure | Requires normalization |
| PricingQuantity | Requires unit/pricing logic | Requires unit/pricing logic | Derived / conditional |
| PricingUnit | pricing/unit | UnitOfMeasure | Requires normalization |
| RegionId | product/region | ResourceLocation | Requires standardization |
| RegionName | product/region lookup | ResourceLocation | Requires standardization |
| ServiceName | product/ProductName | MeterCategory candidate | Requires validation |
| ServiceCategory | product/productFamily | ConsumedService | Requires normalization |

These are initial decisions, not a declaration that every mapping is FOCUS-compliant.

## 4. Cost Field Investigation

The following cost concepts must remain separate:

- `BilledCost`: Cost associated with the billed charge.
- `EffectiveCost`: Cost attributed to usage, including applicable commitment amortization.
- `ContractedCost`: Cost calculated using the contracted unit price and pricing quantity.
- `ListCost`: Cost calculated using the list unit price and pricing quantity.
- `ContractedUnitPrice`: Negotiated unit price.
- `ListUnitPrice`: Published list unit price.

The FOCUS calculation relationship to validate is:

`ContractedCost = ContractedUnitPrice × PricingQuantity`

`ListCost = ListUnitPrice × PricingQuantity`

ConsumedQuantity and PricingQuantity must not automatically be treated as interchangeable.

### Azure Observations

The original Azure Actual dataset exhibits the following relationship:

`Quantity × EffectivePrice = CostInBillingCurrency`

This relationship was verified across the 135,253 original records.

The aggregate Azure `CostInBillingCurrency` and FOCUS `BilledCost` totals match.

However, the Azure FOCUS reference dataset contains rows where BilledCost and EffectiveCost differ. Reservation-related usage and purchase records require separate investigation.

The reference output also shows a potential unit-scaling inconsistency in some pricing fields. This must be investigated before using its ContractedCost values as a calculation reference.

### AWS Observations

The AWS FOCUS reference sample is independent of the synthetic AWS CUR dataset.

Consequently, row-level comparison between these two files cannot establish the transformation formula.

The AWS reference sample contains substantial differences between BilledCost and EffectiveCost. These differences must be investigated using the relevant FOCUS definitions and source metadata.

The synthetic AWS CUR does not provide all the commitment information required for a full amortization-aware EffectiveCost calculation.

The project brief's example mapping of `lineItem/UnblendedCost` to EffectiveCost must be documented and clarified as a project-specific implementation assumption before finalizing the cost transformation.

## 5. Unit and Pricing Investigation

Unit conversion is a priority before validating cost equations.

The investigation must cover:

- ConsumedQuantity and ConsumedUnit.
- PricingQuantity and PricingUnit.
- ContractedUnitPrice and ListUnitPrice.
- Azure units such as `1M`, `10K`, GB and other usage units.
- AWS pricing/unit and usage quantity.
- Unit conversion factors and price scaling.
- Differences between source units and normalized FOCUS units.

A unit conversion reference table will be maintained separately.

No cost equation should be accepted solely because it matches a subset of rows without checking the associated units.

## 6. Other Mapping Issues

### Account Fields

- AWS `bill/PayerAccountId` is the BillingAccountId candidate.
- AWS `lineItem/UsageAccountId` is the SubAccountId candidate.
- Azure `BillingAccountId` and `SubscriptionId` are separate identifiers.
- Missing account names must remain unavailable unless a reliable lookup source exists.

### Geographic Fields

- AWS `product/region` is the appropriate region source candidate.
- AWS `lineItem/AvailabilityZone` represents availability-zone information, not RegionId.
- Azure `ResourceLocation` requires canonical region normalization.

### Provider and Publisher Fields

ProviderName, PublisherName and InvoiceIssuerName are different concepts.

They must be mapped independently using their definitions and source values.

### Service and Resource Fields

- ServiceName and ServiceCategory require separate normalization rules.
- ResourceType must not be inferred through arbitrary combinations of product and meter fields.
- ResourceName may be obtained from a reliable resource name or tag when available.
- ResourceId should preserve the original resource identifier.

### SKU and Pricing Fields

- AWS `pricing/RateId` and `pricing/RateCode` are candidates requiring semantic validation.
- Azure MeterId and PartNumber require individual investigation.
- SkuId and SkuPriceId must not be assigned merely because source columns have similar names.

### Charge and Commitment Fields

ChargeCategory and ChargeClass require explicit source-value normalization.

Commitment-related fields must be mapped only where reliable source information exists.

### Tags

Azure Tags and AWS resourceTags/* must be converted into a common representation while preserving their original keys and values.

## 7. Data Quality and Transformation Rules

- Preserve missing values when the source does not provide applicable information.
- Distinguish null values from actual zero values.
- Preserve negative charges, credits, refunds and adjustments.
- Keep account and resource identifiers as strings.
- Standardize dates, timestamps and time zones.
- Standardize currencies and numeric data types.
- Avoid fabricating missing pricing or resource information.
- Record every derived field and its calculation logic.
- Retain provider identity and source lineage.
- Keep provider-specific extension fields separate from the common FOCUS schema.

## 8. Current Limitations

- The complete standard FOCUS mapping matrix is not yet finalized.
- Unit conversion rules require investigation.
- AWS reference data is not a row-level match for the synthetic AWS CUR.
- AWS EffectiveCost treatment requires clarification.
- Some Azure reference pricing fields require further validation.
- Provider, publisher, service, resource and SKU mappings still need semantic review.
- No claim of complete FOCUS compliance is being made at this stage.

## 9. Next Steps

1. Inspect all 96 Azure FOCUS reference columns.
2. Separate standard FOCUS fields from Azure-specific extensions.
3. Inspect the 44 AWS FOCUS reference columns.
4. Complete the standard FOCUS source-to-target mapping matrix.
5. Validate all cost fields and their calculation relationships.
6. Build the unit conversion reference table.
7. Resolve provider, account, region, service, resource and SKU mapping questions.
8. Define explicit transformation rules for derived fields.
9. Identify unavailable fields and document null-handling rules.
10. Begin AWS and Azure normalization independently.
11. Validate both outputs against the common FOCUS schema.
12. Document assumptions, exceptions and validation results.

## 10. Mapping Workbook – Initial Structure and Schema Investigation

**Date:** 20 December 2026  
**Status:** Initial mapping workbook prepared – In Progress

### 10.1 Mapping Workbook Structure

A mapping workbook was prepared to organize the AWS and Azure source-to-FOCUS investigation.

The workbook contains the following columns:

- FOCUS Columns
- Azure Source
- AWS Source
- Mapping Type
- Transformation Logic
- Validation
- Meaning

The Meaning column records the definitions of the corresponding FOCUS fields to support semantic mapping decisions rather than relying only on similar column names.

### 10.2 FOCUS Field Inventory

The workbook currently contains 97 FOCUS entries, including standard FOCUS fields and Azure-specific extension fields.

The standard fields and provider-specific extensions are being considered separately.

Azure-specific extension fields use the `x_` prefix and provide additional provider-specific billing information.

These extension fields must be distinguished from the common FOCUS schema when preparing the unified AWS and Azure output.

### 10.3 Initial Mapping Work

Initial source-column candidates have been recorded for several fields.

Examples include:

| FOCUS Field | Azure Candidate | AWS Candidate | Initial Mapping Type |
|---|---|---|---|
| BillingCurrency | BillingCurrencyCode | lineItem/CurrencyCode | Direct |
| BillingPeriodStart | BillingPeriodStartDate | bill/BillingPeriodStartDate | Direct |
| BillingPeriodEnd | BillingPeriodEndDate | bill/BillingPeriodEndDate | Direct |
| ChargeDescription | ProductName | lineItem/LineItemDescription | Direct candidate |
| ConsumedQuantity | Quantity | lineItem/UsageAmount | Direct candidate |
| ResourceId | ResourceId | lineItem/ResourceId | Direct candidate |
| SubAccountId | SubscriptionId | lineItem/UsageAccountId | Direct |

These mappings are preliminary and require validation against field definitions, data types and actual source values.

### 10.4 Schema Ordering Observation

During the investigation, an important structural difference was observed in the Azure FOCUS reference dataset.

Provider-specific extension columns are included alongside the standard FOCUS fields rather than necessarily appearing only at the end of the file.

Consequently, the positions of corresponding columns differ between the original Azure dataset, Azure FOCUS reference dataset and AWS datasets.

Column positions must not be used to establish mappings.

All transformations should identify columns by their actual names and explicitly construct the target FOCUS schema.

### 10.5 Transformation and Validation Planning

The workbook includes separate fields for Mapping Type, Transformation Logic and Validation.

The following mapping classifications are being used:

- Direct: Source value can be transferred without a semantic transformation.
- Derived: Target value must be calculated from other fields.
- Normalized: Source representation requires standardization.
- Conditional: Mapping applies only when specific conditions are satisfied.
- Candidate: Potential source mapping that has not yet been validated.
- Unavailable: No reliable source information is currently available.

Mapping status and transformation logic will be updated as the investigation progresses.

### 10.6 Outstanding Investigation

The following work remains:

1. Verify all standard FOCUS field definitions.
2. Identify and separate Azure-specific extension columns.
3. Complete AWS and Azure source-column identification.
4. Investigate cost-field relationships and unit conversions.
5. Define transformation logic for derived fields.
6. Validate direct and conditional mappings using actual records.
7. Document unavailable fields and null-handling rules.
8. Finalize the common FOCUS output schema.

## 11. Mapping Workbook – Detailed Mapping and Transformation Investigation

**Date:** 22 December 2026  
**Status:** Mapping logic under development – In Progress

### 11.1 Workbook Expansion

The mapping workbook has been expanded to include 97 FOCUS entries, covering standard FOCUS fields, Azure-specific extensions and additional account-related fields.

The workbook now includes:

- FOCUS column names.
- Azure source-column candidates.
- AWS source-column candidates.
- Mapping classification.
- Proposed transformation logic.
- Validation status.
- FOCUS field definitions and meanings.

This structure is intended to maintain a clear distinction between source identification, transformation requirements and validation.

### 11.2 Azure Identifier Transformations

Two Azure identifier transformations have been identified for investigation:

**BillingAccountId**

The Azure source `BillingAccountId` contains the account identifier without the complete FOCUS identifier prefix.

Proposed transformation:

`/providers/Microsoft.Billing/billingAccounts/` + `BillingAccountId`

**SubAccountId**

The Azure source `SubscriptionId` requires the subscription resource prefix.

Proposed transformation:

`/subscriptions/` + `SubscriptionId`

These transformations require validation against the supplied Azure FOCUS reference output before implementation.

### 11.3 Charge Period Boundaries

The Azure source `Date` represents a daily billing period.

The FOCUS `ChargePeriodStart` is inclusive, while `ChargePeriodEnd` is exclusive.

Proposed Azure transformation:

- ChargePeriodStart = Date
- ChargePeriodEnd = Date + 1 day

AWS already provides separate usage start and end timestamps through `lineItem/UsageStartDate` and `lineItem/UsageEndDate`.

The transformation must preserve the original timestamp semantics and avoid unnecessary changes to AWS values.

### 11.4 Consumed Unit Standardization

Separate preliminary SQL normalization rules have been drafted for Azure and AWS.

Azure source field: `UnitOfMeasure`

AWS source field: `pricing/unit`

The proposed standardization covers storage, compute, time, request and quantity-based units.

Examples include:

- `1 GB` → `GB`
- `1 GB/Month` → `GB-Month`
- `1 GB Hour` → `GB-Hour`
- `1 Hour` → `Hours`
- `1M`, `1K`, `10K` → standardized quantity units, subject to scale validation.
- `GB-Mo` → `GB-Month`
- `vCPU-Hours` → `vCPU-Hour`
- `Hrs` → `Hours`

These are preliminary rules. Unit labels must be standardized without losing the original measurement scale.

A separate unit conversion reference is required before validating pricing and cost calculations.

### 11.5 Commitment Discount Investigation

The workbook identifies conditional mapping candidates for commitment-related fields.

Azure candidates include:

- `CommitmentDiscountType`
- `benefitId`
- `benefitName`
- `PricingMode`

AWS candidates include `pricing/term`.

The proposed interpretation distinguishes usage-based commitments from spend-based commitments.

The synthetic AWS dataset currently does not contain Reservation or Savings Plan terms. These fields must not be populated with invented commitment information.

Further investigation is required to validate commitment category, type, status and identifier relationships.

### 11.6 Resource Identifier Investigation

The Azure source `ResourceId` is a candidate for direct mapping to FOCUS `ResourceId`.

The AWS source `lineItem/ResourceId` is also a candidate.

However, the synthetic AWS resource identifier format differs from the Azure format.

The identifiers must be inspected for consistency and preserved without assuming that provider-specific resource paths are interchangeable.

### 11.7 Schema and Mapping Implementation Considerations

- Column mapping must use column names rather than column positions.
- Azure-specific `x_` extension columns must be separated from standard FOCUS fields.
- AWS and Azure transformations must be developed independently.
- Provider-specific identifiers must retain their original meaning.
- Prefix additions must be applied consistently and must not create duplicate prefixes.
- Unit standardization and numerical unit conversion must be treated as separate operations.
- Missing commitment information must remain unavailable.
- Proposed SQL transformations must be validated using representative records before full execution.

### 11.8 Outstanding Validation Work

1. Validate BillingAccountId and SubAccountId prefixes against Azure FOCUS reference values.
2. Confirm

**Conclusion:** The initial mapping workbook establishes a structured reference for the provider-to-FOCUS investigation. Further semantic validation and transformation analysis are required before the mapping decisions can be considered final.
