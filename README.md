# Retail Sales Data Cleaning & KPI Pipeline (SQL)

An end-to-end SQL project that takes messy retail sales data from raw CSV files to trusted business KPIs. It profiles data quality issues, cleans them with a full audit trail, validates every fix, integrates four tables, and reports six KPIs against monthly targets.

**Tools:** MySQL, DBeaver
**Skills:** Data profiling, data cleaning, data validation, ETL, SQL joins and views, window functions, KPI design

> Group project completed for the Business Insights & Analytics program at Humber Polytechnic. **My role:** [e.g. I led the data profiling and cleaning steps and wrote the validation queries.]

---

## Business problem

A retailer selling across Online, Store and Marketplace channels in six Canadian provinces needed reliable reporting on revenue, profit, returns and delivery performance. The raw data contained duplicates, missing values, inconsistent labels, currency and percent text in numeric fields, and impossible values. The goal was to clean the data **without losing or inventing information**, then measure performance against monthly targets.

## Data

Four source tables loaded from CSV:

| Table | Description |
|---|---|
| `orders` | One row per order: date, customer, product, quantity, price, discount, shipping, channel, province, delivery days, status, rating |
| `customers` | Customer segment, province, region, city, join date |
| `products` | Category, subcategory, unit cost, list price, supplier |
| `monthly_targets` | Revenue, profit margin, return rate and on-time delivery targets by month and category |

## Approach

### 1. Staging
Raw CSVs are loaded into staging tables with every column as text, so values in the wrong format don't break the import. Staging tables are never modified.

### 2. Data profiling
Checks run before any cleaning:
- Row counts and duplicate keys (including composite keys)
- Missing values in every column
- Currency (`$`, `,`) and percent (`%`) symbols in numeric fields
- Unparseable dates
- Business rule checks (e.g. quantity > 0, discount between 0 and 50%, rating 1 to 5)
- Inconsistent labels (province abbreviations, capitalisation, wrong categories)
- Unmatched customer and product keys
- Province and region mismatches
- Price outliers and orders dated before the customer joined

### 3. Data cleaning with an audit trail
Every change is recorded in a `DataQualityFlag` column instead of silently overwriting or deleting data.

| Issue | Treatment | Flag |
|---|---|---|
| Duplicate orders | Kept one copy of each identical duplicate | — |
| Invalid dates | Set to NULL and flagged | `INVALID_DATE` |
| Missing customer / product key | Set to `UNKNOWN`, kept the order | `MISSING_CUSTOMER` / `MISSING_PRODUCT` |
| Missing unit price | Filled from the product's list price | `IMPUTED_PRICE` |
| Quantity ≤ 0 | Set to NULL, excluded from KPIs | `INVALID_QUANTITY` |
| Discounts typed as whole percentages | Rescaled | `RESCALED_DISCOUNT` |
| Negative shipping cost | Replaced with province and channel average | `NEGATIVE_SHIPPING` |
| Rating outside 1 to 5 | Set to NULL | `INVALID_RATING` |
| Province abbreviations and spellings | Standardised | `PROVINCE_STANDARDIZED` |
| Province contradicting city | Corrected using city | `PROVINCE_CORRECTED` |
| Invalid region labels | Re-derived from province | `REGION_CORRECTED` |
| Wrong product category | Re-derived from subcategory | `CATEGORY_CORRECTED` |
| Capitalisation errors | Fixed | `SUBCATEGORY_CASE_FIXED` / `SUPPLIER_CASE_FIXED` |
| Missing segment / city | Labelled `Unknown`, not guessed | `MISSING_SEGMENT` / `MISSING_CITY` |
| Cost outlier, orders before join date | Kept unchanged, flagged for review | `COST_OUTLIER` / `ORDER_BEFORE_JOINDATE` |

### 4. Validation
- Row counts reconciled between staging and clean tables
- Every business rule re-tested on clean data (all must return zero)
- Before and after values listed for every changed record
- Confirmed staging tables were never modified

### 5. Integration
Views join orders with customers, products and monthly targets using LEFT JOINs so no orders are lost. Checks confirm no orders were dropped or duplicated by the joins.

### 6. KPIs
Six KPIs with clearly defined numerators and denominators:

| KPI | Definition |
|---|---|
| Net Revenue | Quantity × Unit Price × (1 − Discount), Completed orders only |
| Gross Profit | Net Revenue − (Product Cost + Shipping) |
| Profit Margin % | Gross Profit ÷ Net Revenue |
| Average Order Value | Net Revenue ÷ Completed orders |
| Return Rate % | Returned ÷ (Completed + Returned) orders |
| On-Time Delivery % | Delivered within promised days ÷ eligible Online and Marketplace deliveries |

KPIs are broken down by month, category, province, sales channel and customer segment, and compared with monthly targets. A reconciliation check confirms profit equals revenue minus costs.

## Key findings

- [Overall profit margin: X% against a target of Y%]
- [Return rate: X%, highest in ___ category]
- [On-time delivery: X%; ___ channel performed best / worst]
- [Category or month that missed its revenue target the most]

![KPI summary](images/kpi_summary.png)

## How to run

1. Run the `CREATE DATABASE` and staging table sections in `data_cleaning_and_kpis.sql`.
2. In DBeaver, right-click each staging table, choose **Import Data**, select the matching CSV and click through to **Proceed**.
3. Run the rest of the script from top to bottom.

## What I learned

- Profiling before cleaning saves time and prevents wrong assumptions.
- Flagging changes instead of deleting rows keeps the analysis transparent and auditable.
- Clear KPI definitions (especially denominators) matter as much as the SQL itself.
