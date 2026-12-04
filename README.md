# Business & Customer Analytics (Olist E-Commerce)

**How is the business performing, who are the most valuable customers, and why don't they come back?**

SQL analysis of **~100K orders** from Olist, a Brazilian e-commerce marketplace, stored in a
**PostgreSQL database with 8 related tables**, and a **3-page Power BI dashboard** built on SQL views.

---

## Key findings

| # | Finding | Evidence |
|---|---|---|
| 1 | **Growth has stalled** | Revenue grew strongly through 2017 (Black Friday peak in Nov 2017) but plateaued at ~R$ 1M/month in 2018 |
| 2 | **Customers almost never return** | Repeat purchase rate is only **3.0%**; cohort retention stays **below 1%** in every month after the first purchase |
| 3 | **Revenue depends on high-value one-time buyers** | "High-value new" and "At risk (high value)" segments are ~30% of customers but ~55% of revenue |
| 4 | **Late deliveries destroy satisfaction** | Avg review **4.29★ on time vs 2.57★ late**; 54% of late orders get a 1–2★ review vs 9% on time |
| 5 | **Longer delivery → worse reviews** | Reviews fall from ~4.5★ (fast delivery) to ~2★ at 40 days |
| 6 | **Delivery problems are regional** | Late rate ~24% in Alagoas (AL) vs ~6% in São Paulo (SP), where most sellers are |

## Recommendations
1. **Retention first:** launch win-back campaigns (vouchers, reminders) for the ~13.8K "At risk (high value)" customers
2. **Fix delivery in the north and north-east:** regional warehouses or carriers for AL, MA and nearby states
3. **Set realistic delivery estimates** for distant states, since late orders get much worse reviews
4. **Track repeat rate as a core KPI** alongside revenue

---

## Dashboard

**Overview:** revenue, orders, AOV, repeat rate, review score; monthly trend, states, top categories
![Overview](images/power_bi_overview.png)

**Customers:** RFM segments and cohort retention matrix
![Customers](images/power_bi_customers.png)

**Delivery:** review score vs delivery time, late rate by state
![Delivery](images/power_bi_delivery.png)

---

## Approach

| Step | File | What |
|---|---|---|
| 1 | [`01_create_tables.sql`](sql/01_create_tables.sql) | Database schema: 8 tables, primary/foreign keys, data types, CHECK constraint |
| 2 | [`02_load_data.sql`](sql/02_load_data.sql) | Load CSVs with `\copy` |
| 3 | [`03_business_kpis.sql`](sql/03_business_kpis.sql) | KPIs with JOINs, CTEs and window functions (`LAG` for month-over-month growth) |
| 4 | [`04_customer_segmentation.sql`](sql/04_customer_segmentation.sql) | RFM segmentation (`NTILE`, `CASE`) and cohort retention |
| 5 | [`05_powerbi_views.sql`](sql/05_powerbi_views.sql) | Clean views for Power BI (payments/reviews pre-aggregated to avoid row duplication) |
| 6 | `powerbi/olist_dashboard.pbix` | Data model (1:* relationships) and DAX measures (`CALCULATE`, `DIVIDE`, `DISTINCTCOUNT`) |

## Data notes
- Delivered orders only (96,477); revenue = payment value incl. freight, in **Brazilian real (R$)**
- Customers counted by `customer_unique_id`, because `customer_id` changes with every order
- Frequency in RFM is used as a repeat flag: 97% of customers ordered only once
- Geolocation table not used; customer state covers geography

## Tools
PostgreSQL · SQL (JOINs, CTEs, window functions, views) · pgAdmin · Power BI · DAX

## How to run
1. Download the [Olist dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) into `data/`
2. Create a database `olist` and run `sql/01_create_tables.sql`
3. From the project folder: `psql -U postgres -d olist -f sql/02_load_data.sql`
4. Run `03`–`05` in pgAdmin, then open the `.pbix` file and refresh