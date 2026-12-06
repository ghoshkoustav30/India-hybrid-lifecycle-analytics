# India Hybrid Vehicle Lifecycle Value Analysis

SQL portfolio project by **Koustav Ghosh** analyzing which hybrid models drive the highest long-term value in the Indian market. Tool: MySQL (Workbench).

Presentation: [`India_Hybrid_Value_Analysis.pdf`](India_Hybrid_Value_Analysis.pdf) | SQL: [`hybrid_value_analysis.sql`](hybrid_value_analysis.sql)

## Problem Statement

High sales volume does not guarantee profitability. This project evaluates hybrid models on lifecycle value by combining upfront margin, service revenue, reliability, resale strength, and customer loyalty.

**Primary question:** Which hybrid models drive the highest long-term value?

## Data Model

| Table | Key Columns |
|---|---|
| purchases | purchase_id, model_id, customer_id, purchase_date, on_road_price |
| vehicle_models | model_id, model_name, hybrid_type |
| customers | customer_id, income_band |
| service_records | purchase_id, service_cost, warranty_claim_flag |
| resale_data | resale_id, purchase_id, resale_value |

Scope: Honda, Hyundai, Kia, Maruti, Toyota; Sedan, Compact SUV, Mid-size SUV; Mild, Strong, Plug-in; 2017 to 2025.

## Analysis: Code and Findings

### YoY. Year-on-Year Revenue Growth by Hybrid Model

**Question:** How is year-on-year sales revenue growing across hybrid models?

```sql
WITH yearly_sales AS (
    SELECT vm.model_name, YEAR(p.purchase_date) AS sales_year, SUM(p.on_road_price) AS yearly_revenue
    FROM purchases AS p INNER JOIN vehicle_models AS vm ON p.model_id = vm.model_id
    WHERE vm.hybrid_type != 'Non-Hybrid'
    GROUP BY vm.model_name, YEAR(p.purchase_date)
)
SELECT model_name, sales_year, yearly_revenue,
    LAG(yearly_revenue) OVER (PARTITION BY model_name ORDER BY sales_year) AS previous_year_revenue,
    ROUND((yearly_revenue - LAG(yearly_revenue) OVER (PARTITION BY model_name ORDER BY sales_year))
        / LAG(yearly_revenue) OVER (PARTITION BY model_name ORDER BY sales_year) * 100, 2) AS yoy_growth_pct
FROM yearly_sales
ORDER BY model_name, sales_year;
```

**Findings:**

Revenue is volatile per model. Example, Honda Compact SUV Plug-in: +21.23% (2023), -7.85% (2024), -3.95% (2025). First year per model returns NULL.

### Q1. Highest Lifetime Profit per Vehicle

**Question:** Which hybrid models generate the highest lifetime profit per vehicle?

```sql
SELECT vm.model_name, COUNT(p.purchase_id) AS vehicles_sold,
    AVG(p.on_road_price) AS avg_sale_price,
    AVG(IFNULL(sr.total_service_cost,0)) AS avg_service_cost,
    AVG(IFNULL(r.resale_value,0)) AS avg_resale_value,
    AVG(p.on_road_price - IFNULL(sr.total_service_cost,0) + IFNULL(r.resale_value,0)) AS avg_lifetime_value
FROM purchases AS p INNER JOIN vehicle_models AS vm ON p.model_id = vm.model_id
LEFT JOIN (
    SELECT purchase_id, SUM(service_cost) AS total_service_cost
    FROM service_records
    GROUP BY purchase_id
) AS sr ON p.purchase_id = sr.purchase_id
LEFT JOIN resale_data r ON p.purchase_id = r.purchase_id
GROUP BY vm.model_name
ORDER BY avg_lifetime_value DESC;
```

**Findings:**

| Rank | Model | Avg Lifetime Value |
|---|---|---|
| 1 | Hyundai Mid-size SUV Plug-in | 2,645,286 |
| 2 | Kia Sedan Strong | 2,610,105 |
| 3 | Toyota Sedan Strong | 2,559,467 |

Service cost is flat (~24K) across models; price and resale drive the ranking.

### Q2. Revenue-to-Risk Ratio by Hybrid Type

**Question:** Which hybrid types deliver the best revenue-to-risk ratio?

```sql
SELECT vm.hybrid_type, COUNT(p.purchase_id) AS vehicles,
    ROUND(AVG(p.on_road_price), 2) AS avg_price,
    ROUND(AVG(sr.warranty_claims), 2) AS avg_warranty_claims,
    ROUND(AVG(p.on_road_price) / (1 + AVG(sr.warranty_claims)), 2) AS revenue_risk_score
FROM purchases AS p INNER JOIN vehicle_models vm ON p.model_id = vm.model_id
LEFT JOIN (
    SELECT purchase_id, SUM(warranty_claim_flag) AS warranty_claims
    FROM service_records
    GROUP BY purchase_id
) AS sr ON p.purchase_id = sr.purchase_id
GROUP BY vm.hybrid_type
ORDER BY revenue_risk_score DESC;
```

**Findings:**

| Hybrid Type | Vehicles | Avg Price | Avg Claims | Score |
|---|---|---|---|---|
| Strong | 28,186 | 1,889,718 | 0.36 | 1,385,612 |
| Plug-in | 28,442 | 1,738,840 | 0.37 | 1,270,983 |
| Mild | 28,372 | 1,697,011 | 0.37 | 1,237,237 |

Warranty claims are near-identical; price decides the ranking.

### Q3. Downstream Service Revenue

**Question:** Which models create the most downstream revenue?

```sql
SELECT vm.model_name, COUNT(DISTINCT p.purchase_id) AS vehicles,
    ROUND(SUM(sr.service_cost),2) AS total_service_revenue,
    ROUND(AVG(sr.service_cost), 2) AS avg_service_ticket,
    ROUND(SUM(sr.service_cost) / COUNT(DISTINCT p.purchase_id),2) AS service_revenue_per_vehicle
FROM purchases AS p INNER JOIN vehicle_models AS vm ON p.model_id = vm.model_id
    INNER JOIN service_records sr ON p.purchase_id = sr.purchase_id
GROUP BY vm.model_name
ORDER BY service_revenue_per_vehicle DESC;
```

**Findings:**

| Rank | Model | Service Revenue / Vehicle |
|---|---|---|
| 1 | Toyota Mid-size SUV Mild | 27,476 |
| 2 | Maruti Sedan Strong | 27,403 |
| 3 | Kia Compact SUV Plug-in | 27,267 |

Kia Compact SUV Mild has the highest total service revenue (48.1M). Range across models is narrow (26.9K to 27.5K).

### Q4. Resale Value Retention

**Question:** Which hybrid models retain value best?

```sql
SELECT vm.model_name, COUNT(r.resale_id) AS resold_units,
    ROUND(AVG(p.on_road_price),2) AS avg_purchase_price,
    ROUND(AVG(r.resale_value),2) AS avg_resale_price,
    CONCAT(ROUND(AVG(r.resale_value / p.on_road_price) * 100, 2), "%") AS resale_retention_percent
FROM resale_data AS r INNER JOIN purchases AS p ON r.purchase_id = p.purchase_id
    INNER JOIN vehicle_models AS vm ON p.model_id = vm.model_id
GROUP BY vm.model_name
HAVING resold_units > 50
ORDER BY resale_retention_percent DESC;
```

**Findings:**

| Rank | Model | Retention |
|---|---|---|
| 1 | Toyota Sedan Plug-in | 45.34% |
| 2 | Hyundai Compact SUV Strong | 45.31% |
| 3 | Maruti Compact SUV Plug-in | 45.30% |

All models fall between 44.99% and 45.34%; differences are marginal.

### Q5. Customer Segment Profitability

**Question:** Which customer segments make hybrids truly profitable?

```sql
SELECT c.income_band, COUNT(p.purchase_id) AS vehicles,
    ROUND(AVG(p.on_road_price),2) AS avg_price,
    ROUND(AVG(IFNULL(r.resale_value,0)), 2) AS avg_resale,
    ROUND(AVG(p.on_road_price + IFNULL(r.resale_value,0)), 2) AS revenue_per_customer
FROM purchases AS p INNER JOIN customers AS c ON p.customer_id = c.customer_id
    LEFT JOIN resale_data r ON p.purchase_id = r.purchase_id
GROUP BY c.income_band
ORDER BY revenue_per_customer DESC;
```

**Findings:**

| Income Band | Vehicles | Value / Vehicle |
|---|---|---|
| High | 13,019 | 2,465,545 |
| Upper-Mid | 25,390 | 2,177,741 |
| Mid | 33,736 | 1,900,705 |
| Low | 12,855 | 1,714,904 |

High income yields the most value; Mid income gives the most volume.

### Q6. Multi-Car Lifetime Value

**Question:** Which hybrid models drive multi-car lifetime value?

```sql
SELECT vm.model_name, COUNT(DISTINCT p.customer_id) AS unique_buyers,
    COUNT(p.purchase_id) AS total_purchases,
    COUNT(p.purchase_id) / COUNT(DISTINCT p.customer_id) AS purchases_per_customer
FROM purchases AS p INNER JOIN vehicle_models AS vm ON p.model_id = vm.model_id
GROUP BY vm.model_name
HAVING unique_buyers > 100
ORDER BY purchases_per_customer DESC;
```

**Findings:**

| Rank | Model | Purchases / Customer |
|---|---|---|
| 1 | Maruti Compact SUV Plug-in | 1.0354 |
| 2 | Hyundai Sedan Plug-in | 1.0347 |
| 3 | Toyota Mid-size SUV Strong | 1.0343 |

All models sit near 1.03: repeat buying is minimal.

## Key Findings

- Strong Hybrids have the best revenue-to-risk score.
- Hyundai Mid-size SUV Plug-in leads lifetime value (~2.65M INR), driven by price and resale.
- High-income buyers deliver the most value per vehicle (~1.4x Low income).
- Service revenue (~27K/vehicle), resale retention (~45%), warranty claims (0.36 to 0.37) and repeat purchases (~1.03) barely differ across models.

## Business Recommendations

1. Prioritize Strong Hybrids, with Plug-in as second priority.
2. Push Hyundai Mid-size SUV Plug-in and Kia/Toyota Strong sedans.
3. Target High and Upper-Mid income segments; use Mid income for volume.
4. Build service offerings around top service earners (Kia Compact SUV Mild, Toyota Mid-size SUV Mild, Maruti Sedan Strong).
5. Do not use resale retention or warranty claims to differentiate models.
6. Do not budget for repeat purchases without further evidence.
7. Forecast YoY revenue per model; avoid extrapolating single-year spikes.

## Limitations

- Dataset appears synthetic (near-identical metrics across models).
- Q1 adds resale value to price, treating resale as company revenue; validate this formula.
- Q4 orders by a CONCAT string; order by the numeric expression instead.
- Q5 `revenue_per_customer` is per vehicle, not per customer.
- `IFNULL(..., 0)` treats unsold or unserviced vehicles as zero, which can skew averages.

## Author

Koustav Ghosh
