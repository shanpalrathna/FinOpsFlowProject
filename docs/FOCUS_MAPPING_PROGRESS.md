# FOCUS 1.0 – Provider Mapping Progress

**Project:** FinOpsFlow – Cloud Cost Intelligence & Unit Economics Engine  
**Phase:** Week 2 – FOCUS Normalization  
**Status:** Mapping investigation and validation in progress  
**Last Updated:** 23 December 2026

---

## 1. Objective and scope

The objective is to normalize provider-specific AWS and Azure billing data into a common FOCUS 1.0 schema.

AWS Legacy Cost and Usage Reports (CUR) and Azure Cost Management billing data differ in field names, structures, pricing conventions, units and cost treatment. This document records the source-to-target mapping investigation, observed data relationships, validation results, implementation decisions and unresolved issues.

The mapping workbook currently contains **97 entries**. These include standard FOCUS fields and Azure-specific extension fields; the 97 entries must not be described as 97 standard FOCUS fields. Provider-specific `x_` fields are to be kept separate from the common schema.

The aim is to finish a defensible mapping specification before implementing the AWS and Azure normalization pipelines independently.

## 2. Source datasets

### 2.1 AWS synthetic Legacy CUR-style source

- Records: **100,000**
- Columns: **46**
- Main cost source: `lineItem/UnblendedCost`
- Currency: `lineItem/CurrencyCode`
- Payer account: `bill/PayerAccountId`
- Usage account: `lineItem/UsageAccountId`
- Resource: `lineItem/ResourceId`
- Dataset is synthetic and intended for development and testing.
- It does not contain real AWS billing records or all commitment/amortization information needed for a complete real-world EffectiveCost calculation.

The source includes fields such as `lineItem/UsageAmount`, `lineItem/UnblendedRate`, `pricing/publicOnDemandRate`, `pricing/publicOnDemandCost`, `pricing/unit`, `pricing/term`, and `product/region`.

### 2.2 AWS FOCUS reference

- Records: **100,000**
- Columns: **44**
- This is a separate standardized AWS FOCUS sample.
- It is useful for inspecting FOCUS field structure and provider conventions.
- It is **not** a row-level transformation output of the synthetic AWS CUR. It cannot be used to prove row-level mapping formulas between those two files.

### 2.3 Azure original source

- File: `EA-Cost-Actual.csv`
- Records: **135,253**
- Columns: **55**
- Cost source: `CostInBillingCurrency`
- Currency: `BillingCurrencyCode`
- Billing account: `BillingAccountId`
- Subscription: `SubscriptionId`
- Resource: `ResourceId`
- Daily date field: `Date`

### 2.4 Azure FOCUS reference

- File: `EA-Cost-FOCUS_1.0.csv`
- Records: **135,272**
- Columns: **96**
- Used to inspect Azure's FOCUS output, field values and provider-specific extensions.
- It is a reference dataset, not a replacement for independently transforming the original Azure source.

Other Azure files available in the sample package include `EA-Cost-Amortized.csv` and `EA-Prices.csv`. The Actual and Amortized cost files represent different cost views and should not be appended together as if they were the same billing records.

## 3. Mapping workbook and mapping classifications

The current workbook (`Workbook1(3).xlsx`) has 97 entries and the following columns:

- FOCUS Columns
- Azure Source
- AWS Source
- Mapping Type
- Transformation Logic
- Validation
- Meaning

The Meaning column is used to make decisions from field definitions and semantics, not just similar-looking column names.

The mapping classifications are:

| Classification | Meaning |
|---|---|
| Direct | Source value can be transferred without a semantic transformation. |
| Derived | Target value must be calculated from other fields. |
| Normalized | Source representation requires standardization. |
| Conditional | Mapping applies only when specified conditions are met. |
| Candidate | Potential source mapping that has not yet been validated. |
| Unavailable | No reliable source information is currently available. |

A candidate mapping is not a final decision. Transformation logic and validation status must be recorded separately.

## 4. Current source-to-FOCUS mapping overview

The following table summarizes the main mappings investigated so far. It is an overview, not a replacement for the detailed 97-entry workbook.

| FOCUS field | AWS source / candidate | Azure source / candidate | Current position |
|---|---|---|---|
| BillingAccountId | `bill/PayerAccountId` | `BillingAccountId` with FOCUS resource prefix | Candidate; Azure prefix needs final validation |
| BillingCurrency | `lineItem/CurrencyCode` | `BillingCurrencyCode` | Direct candidate |
| BillingPeriodStart | `bill/BillingPeriodStartDate` | `BillingPeriodStartDate` | Direct candidate |
| BillingPeriodEnd | `bill/BillingPeriodEndDate` | `BillingPeriodEndDate` | Direct candidate |
| SubAccountId | `lineItem/UsageAccountId` | `SubscriptionId` with `/subscriptions/` prefix | Candidate; Azure prefix needs final validation |
| SubAccountName | Not available in current AWS source | `SubscriptionName` | Azure available; AWS unavailable |
| ResourceId | `lineItem/ResourceId` | `ResourceId` | Direct candidate; preserve provider-specific identifiers |
| ChargeDescription | `lineItem/LineItemDescription` | `ProductName` | Direct candidate; semantic validation required |
| ConsumedQuantity | `lineItem/UsageAmount` | `Quantity` | Direct candidate |
| ConsumedUnit | `pricing/unit` candidate | `UnitOfMeasure` | Normalize; do not assume pricing and consumed units are identical |
| PricingQuantity | Derived from AWS usage and pricing unit | Derived from Azure `Quantity` and unit scale | Derived |
| PricingUnit | `pricing/unit` | `UnitOfMeasure` | Normalize independently from ConsumedUnit |
| BilledCost | `lineItem/UnblendedCost` | `CostInBillingCurrency` | Direct source mapping candidate; validate FOCUS semantics |
| EffectiveCost | Not fully derivable from current synthetic source | Requires cost-treatment validation | Conditional / unresolved |
| ContractedUnitPrice | `lineItem/UnblendedRate` candidate | `UnitPrice` candidate | Under validation |
| ContractedCost | Contracted unit price × PricingQuantity | Contracted unit price × PricingQuantity | Derived |
| ListUnitPrice | `pricing/publicOnDemandRate` candidate | `PayGPrice` candidate | Under validation |
| ListCost | List unit price × PricingQuantity | List unit price × PricingQuantity | Derived |
| RegionId / RegionName | `product/region` | `ResourceLocation` | Normalize / validate |
| ServiceName | `product/ProductName` | `MeterCategory` candidate | Validate |
| ServiceCategory | `product/productFamily` | `ConsumedService` candidate | Normalize |
| Tags | `resourceTags/*` | `Tags` | Normalize while preserving keys and values |

## 5. Cost field investigation

These cost concepts must remain separate:

- **BilledCost:** Cost associated with the billed charge.
- **EffectiveCost:** Cost attributed to usage, including applicable commitment amortization.
- **ContractedCost:** Cost calculated using the contracted unit price and pricing quantity.
- **ListCost:** Cost calculated using the list unit price and pricing quantity.
- **ContractedUnitPrice:** Negotiated or contracted unit price.
- **ListUnitPrice:** Published list unit price.

The core calculation relationships being used for validation are:

```text
ContractedCost = ContractedUnitPrice × PricingQuantity
ListCost       = ListUnitPrice × PricingQuantity
```

These equations depend on compatible units. They must not be applied until PricingQuantity and the relevant price denominator have been checked.

### 5.1 BilledCost: direct mapping versus validation formula

The intended source mappings are:

- AWS: `lineItem/UnblendedCost` → BilledCost candidate.
- Azure: `CostInBillingCurrency` → BilledCost candidate.

BilledCost should be mapped from the source cost field, rather than replaced by a newly calculated rate-times-quantity expression.

For AWS, the expression:

```text
lineItem/UsageAmount × lineItem/UnblendedRate
```

can be used as a **consistency check** against `lineItem/UnblendedCost`. It is not a substitute for the direct source mapping. The workbook's revised expression uses UsageAmount, not NormalizedUsageAmount; this is the appropriate quantity to test against the UnblendedRate relationship for the relevant rows.

### 5.2 Azure cost observations

The following relationship was observed across the 135,253-row Azure Actual source:

```text
Quantity × EffectivePrice = CostInBillingCurrency
```

The aggregate Azure `CostInBillingCurrency` and FOCUS `BilledCost` totals match.

However, `EffectivePrice` must not be assumed to be FOCUS EffectiveCost. In the Azure reference, BilledCost and EffectiveCost can differ, including for commitment-related usage.

Measured observations from the source investigation:

- `EffectivePrice = 0`: **4,270 rows**.
- `EffectivePrice = 0` and `EffectivePrice` differs from `UnitPrice`: **66 rows**.
- `UnitPrice` and `PayGPrice` differ exactly: **136 rows**.
  - **114** differences are very small precision differences.
  - **22** are meaningful price differences and were associated with Spot pricing rows.

The 66-row result is the measured count from the source analysis. If another filter reports 67, the filter conditions should be compared before reconciling the difference.

### 5.3 ContractedUnitPrice and ListUnitPrice candidates

Current leading Azure candidates:

- `UnitPrice` → ContractedUnitPrice.
- `PayGPrice` → ListUnitPrice.

These are candidates under validation, not finalized semantic decisions. Do not indiscriminately fall back between UnitPrice and PayGPrice: the two fields can differ materially, particularly for Spot rows.

Current leading AWS candidates:

- `lineItem/UnblendedRate` → ContractedUnitPrice candidate.
- `pricing/publicOnDemandRate` → ListUnitPrice candidate.

The source definitions, pricing units and values must be checked before finalizing these mappings.

### 5.4 ContractedCost and ListCost

The workbook's current formulas should be expressed consistently using the FOCUS pricing quantity:

```text
ContractedCost = ContractedUnitPrice × PricingQuantity
ListCost       = ListUnitPrice × PricingQuantity
```

For Azure, `PayGPrice × Quantity` is not a safe general ListCost formula where PricingQuantity differs from Quantity. For AWS, `pricing/publicOnDemandCost` can be investigated as a source value or validation reference, but the common derived relationship should use ListUnitPrice and PricingQuantity when those fields are available and semantically compatible.

### 5.5 EffectiveCost

EffectiveCost remains unresolved for both providers.

- The Azure Actual file's `EffectivePrice` is a unit-price field and must not be mapped directly to EffectiveCost.
- The Azure FOCUS reference contains cases where BilledCost is zero but EffectiveCost is non-zero.
- The synthetic AWS Legacy CUR does not contain the complete commitment and amortization information needed for a general real-world EffectiveCost calculation.
- The project brief's example of mapping `lineItem/UnblendedCost` to EffectiveCost should be treated as a project-specific assumption requiring clarification, not as a general FOCUS rule.

Do not calculate or populate EffectiveCost by simply copying EffectivePrice or BilledCost unless an explicitly documented project rule and validation support that choice.

## 6. Azure unit and pricing quantity investigation

A separate file, `Units Conversion Test Sample.xlsx`, was analysed. It contains **626 records**.

The observed relationships across all 626 rows were:

```text
ConsumedQuantity = Quantity
PricingQuantity  = Quantity × Units
```

Both relationships held for all 626 sample records within numerical tolerance.

PricingQuantity equalled ConsumedQuantity in only **41.05%** of the sample. This confirms that ConsumedQuantity and PricingQuantity must not be treated as interchangeable.

The conversion factor is derived from the source `UnitOfMeasure` and the applicable unit scale. It is not a separate source field in the tested sample.

Examples observed in the sample:

| UnitOfMeasure | Conversion factor applied to Quantity |
|---|---:|
| `10K` | 0.0001 |
| `1M` | 0.000001 |
| `50K` | 0.00002 |
| `1 GB` | 1 |
| `1 Hour` | 1 |
| `1 GB/Month` | 1 |
| `1/Hour` | 1 |
| `1/Month` | 1 |
| `1/Day` | 1 |

The sample did not contain every unit mentioned in the workbook's proposed rules. In particular, `1K`, `100K`, `10K/Month`, `1 GB Hour` and `1 GiB Hour` were not present in the 626 tested rows; their proposed conversion rules have not been empirically verified by this sample.

### 6.1 Unit label caution

The proposed normalizations include:

- `1 GB` → `GB`
- `1 GB/Month` → `GB-Month`
- `1 GB Hour` → `GB-Hour`
- `1 GiB Hour` → `GiB-Hour`
- `1 Hour` → `Hours`
- `GB-Mo` → `GB-Month`
- `vCPU-Hours` → `vCPU-Hour`
- `Hrs` → `Hours`

However, labels such as `1/Hour`, `1/Month` and `1/Day` represent rate denominators or inverse units. They should not automatically be rewritten as `Hours`, `Months` or `Days`. Preserve their semantics unless the FOCUS unit definition and reference values support a different canonical representation.

### 6.2 ConsumedUnit versus PricingUnit

ConsumedUnit and PricingUnit are related but distinct concepts. They must not automatically be forced to the same value.

The pipeline should:
1. preserve the original provider unit for traceability;
2. normalize the consumed unit and pricing unit according to their respective meanings;
3. calculate PricingQuantity using a documented conversion factor;
4. validate that the unit denominator of each unit price is compatible with PricingQuantity.

## 7. Azure Actual versus FOCUS reference: row ordering

The Azure Actual source has **135,253 rows**, while the Azure FOCUS reference has **135,272 rows**.

The first 626 records were found to align in sequence. Starting at the next record, the row order differs. Therefore, comparing the files by row number is not a reliable way to identify missing records.

An example investigated:

- Azure Actual row 627 contains a Virtual Machines BS Series B2s usage record.
- The corresponding record was found in the Azure FOCUS reference at row **114,460**, not row 627.
- The FOCUS record includes BilledCost `0`, EffectiveCost `0.011`, ContractedCost `0.024471`, ContractedUnitPrice `0.0416`, ListCost `0.024471`, ListUnitPrice `0.0416`, PricingQuantity `0.588235`, PricingUnit `Hours`, CommitmentDiscountType `Savings Plan`, and CommitmentDiscountStatus `Used`.

This demonstrates that the apparent row omission at row 627 was actually a row-order difference for that record. It does not establish that every source record has been matched or explain all 19 additional rows in the FOCUS reference.

**Next validation requirement:** compare the datasets using robust composite keys or multiset matching, not positional row comparison. Investigate unmatched records and duplicate keys before making any claim that records were added or dropped.

## 8. Commitment discount investigation

Azure commitment-related candidates include:

- `benefitId`
- `benefitName`
- `PricingMode`

The workbook currently proposes:

- `benefitId` → CommitmentDiscountId, conditionally.
- `benefitName` → CommitmentDiscountName, conditionally.
- `PricingMode` → CommitmentDiscountType candidate, subject to value normalization.
- CommitmentDiscountStatus requires further investigation.

For the inspected Azure Savings Plan example, the FOCUS reference has a populated CommitmentDiscountId, CommitmentDiscountType `Savings Plan` and CommitmentDiscountStatus `Used`.

For AWS, `pricing/term` is a candidate input for commitment classification, but it is not itself a CommitmentDiscountId. The current synthetic AWS dataset does not contain Reservation or Savings Plan terms. Do not invent commitment identifiers, names or statuses for it.

## 9. Other mapping considerations

### 9.1 Account identifiers

- AWS `bill/PayerAccountId` is the BillingAccountId candidate.
- AWS `lineItem/UsageAccountId` is the SubAccountId candidate.
- Azure `BillingAccountId` and `SubscriptionId` represent different levels and must remain distinct.
- Proposed Azure identifier formats:
  - BillingAccountId: `/providers/Microsoft.Billing/billingAccounts/` + `BillingAccountId`
  - SubAccountId: `/subscriptions/` + `SubscriptionId`
- Validate these prefixes against the supplied Azure FOCUS reference before implementation.
- Do not fabricate account names where no reliable lookup source exists.

### 9.2 Charge period boundaries

Azure `Date` represents a daily billing period. The proposed transformation is:

```text
ChargePeriodStart = Date
ChargePeriodEnd   = Date + 1 day
```

The end is exclusive. Validate this interpretation against the reference output.

AWS provides `lineItem/UsageStartDate` and `lineItem/UsageEndDate`; preserve their timestamp semantics and avoid unnecessary changes.

### 9.3 Geographic fields

- AWS `product/region` is the region source candidate.
- AWS `lineItem/AvailabilityZone` represents an availability zone, not a region.
- Azure `ResourceLocation` requires canonical region normalization.
- Do not derive RegionId from AvailabilityZone.

### 9.4 Provider, publisher and invoice issuer

ProviderName, PublisherName and InvoiceIssuerName are separate concepts. Map them independently according to their definitions and source values.

### 9.5 Service and resource fields

- ServiceName and ServiceCategory require separate normalization rules.
- AWS `product/ProductName` and `product/productFamily` are candidates requiring validation.
- Azure `MeterCategory` and `ConsumedService` are candidates requiring validation.
- ResourceType must not be inferred from arbitrary combinations of product and meter fields.
- ResourceName may be sourced from a reliable resource name or tag where available.
- Preserve ResourceId as the original provider-specific identifier.

### 9.6 SKU and pricing fields

- AWS `pricing/RateId` and `pricing/RateCode` are candidates requiring semantic validation.
- Azure `MeterId` and `PartNumber` require individual investigation.
- Do not assign SkuId or SkuPriceId merely because a source column has a similar name.

### 9.7 Charge category and class

ChargeCategory and ChargeClass require explicit normalization of source values. Commitment-related classifications must only be populated where reliable source information exists.

### 9.8 Tags

Convert Azure Tags and AWS `resourceTags/*` into a common representation while preserving original tag keys and values. Do not discard provider-specific tag information during normalization.

## 10. Transformation and data quality rules

- Preserve missing values where the source does not provide applicable information.
- Distinguish null values from actual zero values.
- Preserve negative charges, credits, refunds and adjustments.
- Keep account and resource identifiers as strings.
- Standardize dates, timestamps and time zones without changing their meaning.
- Standardize currencies and numeric data types.
- Do not fabricate missing pricing, commitment or resource information.
- Record every derived field and its calculation logic.
- Retain provider identity and source lineage.
- Keep provider-specific extension fields separate from the common FOCUS schema.
- Map columns by name, never by column position.
- Build AWS and Azure transformations independently, then validate both against the same common target schema.
- Treat unit-label normalization and numerical unit conversion as separate operations.
- Validate formulas using representative records and compatible units before applying them to the full datasets.

## 11. Current progress as of 23 December 2026

### Completed or established

1. Prepared and expanded the mapping workbook to 97 entries, including standard FOCUS fields and Azure-specific extensions.
2. Recorded source candidates, mapping classifications, transformation logic, validation status and FOCUS meanings in the workbook.
3. Confirmed the Azure source relationship `Quantity × EffectivePrice = CostInBillingCurrency` across 135,253 records.
4. Confirmed that the Azure Actual and FOCUS BilledCost aggregate totals match.
5. Analysed the 626-row unit conversion sample:
   - ConsumedQuantity equals Quantity in all 626 rows.
   - PricingQuantity equals Quantity multiplied by the sample's Units factor in all 626 rows.
6. Identified the measured Azure price differences:
   - 4,270 rows with EffectivePrice equal to zero.
   - 66 rows where EffectivePrice is zero and differs from UnitPrice.
   - 136 exact UnitPrice versus PayGPrice differences, of which 114 are very small precision differences and 22 are meaningful differences associated with Spot pricing.
7. Identified UnitPrice and PayGPrice as separate Azure price candidates for ContractedUnitPrice and ListUnitPrice respectively; final semantic validation remains open.
8. Established that BilledCost should be mapped directly from the source cost field, with rate-times-quantity used as a validation check rather than a replacement.
9. Established the intended derived cost relationships using PricingQuantity:
   - ContractedCost = ContractedUnitPrice × PricingQuantity.
   - ListCost = ListUnitPrice × PricingQuantity.
10. Found the investigated Azure Actual row 627 record in the FOCUS reference at row 114,460, showing that positional comparison is unreliable.
11. Identified that the AWS synthetic CUR and AWS FOCUS reference are independent datasets and cannot be compared row by row.
12. Identified that the current synthetic AWS source does not support complete real-world commitment amortization calculations.

### In progress / unresolved

1. Finalize the semantic mapping of ContractedUnitPrice and ListUnitPrice for both providers.
2. Determine the correct EffectiveCost logic for Azure and the project-specific treatment expected for synthetic AWS.
3. Complete robust composite-key or multiset matching between Azure Actual and Azure FOCUS to investigate the 19-row count difference and any unmatched records.
4. Finalize ConsumedUnit and PricingUnit canonical labels, especially inverse/rate units.
5. Validate all proposed unit conversion factors not represented in the 626-row sample.
6. Validate Azure BillingAccountId and SubAccountId prefixes.
7. Validate ChargePeriodStart and exclusive ChargePeriodEnd handling.
8. Complete provider, publisher, invoice issuer, service, resource, SKU, charge category and charge class mappings.
9. Confirm commitment discount type, ID, name and status conditions.
10. Separate all standard FOCUS fields from Azure-specific extension fields in the final output schema.
11. Finish the mapping matrix and document unavailable fields and conditional rules.

## 12. Next implementation steps

1. Continue resolving the outstanding cost and unit mappings in the workbook.
2. Build a provider-specific Azure transformation for the validated fields and test it against representative Actual/FOCUS records.
3. Build the AWS transformation independently using the synthetic Legacy CUR source.
4. Explicitly define the common standard FOCUS output schema and keep provider extensions separate.
5. Add validation checks for required fields, data types, null handling, units, cost equations and duplicate/unmatched records.
6. Compare provider outputs against the common schema without assuming row-order alignment.
7. Document all project-specific assumptions, especially EffectiveCost treatment and limitations of the synthetic AWS source.
8. Only mark a mapping as validated when the field definition, source values, transformation and representative output checks agree.

---

**Overall status:** The mapping investigation has progressed from initial source identification to detailed unit and pricing analysis. Several important relationships are now supported by sample-level checks, but cost semantics, EffectiveCost, unit naming and complete Azure reference reconciliation remain open. The mapping is not yet finalized, and no claim of complete FOCUS compliance is being made.
