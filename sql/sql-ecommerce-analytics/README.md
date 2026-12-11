# E-Commerce Sales Analytics using SQL

End-to-end SQL analysis of an Indian e-commerce store (Jan 2025 – Jun 2026): schema design, data generation, and **12 business questions** answered with CTEs, window functions, and conditional aggregation.

**Author:** Chinnareddy Venkata Krishna Sri · [GitHub](https://github.com/ckrishnashree139-cpu) · [LinkedIn](https://linkedin.com/in/chinnareddy-venkata-krishna-sri-31220b393)

## Dataset

| Table | Rows | Description |
|---|---|---|
| `customers` | 300 | Customer, city, signup date |
| `products` | 18 | 5 categories, list price |
| `orders` | 1,919 | Order date and status (Delivered / Returned / Cancelled) |
| `order_items` | 2,895 | Line items with quantity and discount |

Data is synthetic, generated deterministically (`seed=42`) with realistic behaviour: skewed customer activity, festive-season (Oct–Nov) peaks, and 0–20% discounts.

```mermaid
erDiagram
    customers ||--o{ orders : places
    orders ||--|{ order_items : contains
    products ||--o{ order_items : "sold as"
    customers { int customer_id PK
                text customer_name
                text city
                date signup_date }
    orders { int order_id PK
             int customer_id FK
             date order_date
             text status }
    order_items { int order_item_id PK
                  int order_id FK
                  int product_id FK
                  int quantity
                  real unit_price
                  real discount_pct }
    products { int product_id PK
               text product_name
               text category
               real unit_price }
```

## SQL Concepts Demonstrated

- **Schema design:** primary/foreign keys, `CHECK` constraints, indexes, a reusable view (`v_sales`)
- **CTEs**, including multi-stage pipelines (RFM, cohort retention)
- **Window functions:** `LAG`, `RANK`, `DENSE_RANK`, `NTILE`, running `SUM() OVER`, share-of-total `SUM(SUM()) OVER ()`
- **Conditional aggregation:** `CASE WHEN` inside `COUNT`/`MAX` for pivots and rates
- **Date analytics:** month bucketing, quarter indexing, recency and inter-order gaps

## Business Questions & Key Findings

| # | Question | Technique | Finding |
|---|---|---|---|
| 1 | Headline KPIs | Scalar subqueries | ₹73.65 L revenue, 1,654 delivered orders, AOV ₹4,453, 7.97% returns, 5.84% cancellations |
| 2 | Monthly trend & MoM growth | `LAG`, running total | Oct 2025 was the peak month (₹8.47 L, +66.8% MoM), driven by festive demand |
| 3 | Category revenue share | `SUM(SUM()) OVER ()` | Home & Kitchen (29.3%) and Electronics (26.5%) generate 56% of revenue |
| 4 | Top product per category | `DENSE_RANK` + `PARTITION BY` | Air Fryer alone brings in ₹9.78 L, the single biggest product |
| 5 | Top 10 customers by LTV | Joins + aggregation | Top customer: 35 orders, ₹1.80 L lifetime value |
| 6 | Revenue concentration (Pareto) | `NTILE(5)` | Top 20% of customers drive **56.1%** of revenue |
| 7 | RFM segmentation | 3× `NTILE` + `CASE` | 65 "Champions" contribute ₹40.5 L (55%); 42 "At Risk" customers hold ₹9.35 L worth retaining |
| 8 | Repeat purchase rate | `LAG` over dates | 87.4% of buyers return; average 42 days between orders |
| 9 | Quarterly cohort retention | Cohort pivot | Retention holds at roughly 50–67% through three quarters |
| 10 | City performance | `RANK` | Pune leads revenue (₹14.9 L); Bengaluru has high revenue per customer with fewer customers |
| 11 | Return rate by category | Conditional `COUNT DISTINCT` | Books have the highest return rate (8.9%); Sports the lowest (6.6%) |
| 12 | Discount impact | `CASE` banding | 15–20% discounts don't increase units per line (1.27 vs 1.32), so ₹3.8 L in discounts bought no volume |

### Recommendations
1. **Reallocate discount spend:** deep discounts don't lift basket size; target them at "At Risk" customers instead of everyone.
2. **Win-back campaign** for the 42 At-Risk customers, who average 4.5 past orders but haven't bought in ~150 days.
3. **Stock up Home & Kitchen and Electronics before October**, the peak month.
4. **Expand in Bengaluru:** high value per customer but a small customer base.

## Project Structure

```
sql-ecommerce-analytics/
├── sql/
│   ├── 01_schema.sql        # tables, constraints, indexes, v_sales view
│   ├── 02_seed.sql          # generated INSERT data
│   └── 03_analysis.sql      # 12 business queries
├── scripts/
│   └── generate_data.py     # deterministic data generator
├── results/                 # CSV output of every query
└── run_analysis.py          # builds the DB and exports results
```

## How to Run

Requires only Python 3 (SQLite is built in).

```bash
git clone https://github.com/ckrishnashree139-cpu/sql-ecommerce-analytics.git
cd sql-ecommerce-analytics
python run_analysis.py        # creates ecommerce.db and results/*.csv
```

Or use the SQLite CLI or DB Browser for SQLite: run `sql/01_schema.sql`, then `02_seed.sql`, then any query from `03_analysis.sql`.
