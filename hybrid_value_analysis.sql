-- India Hybrid Vehicle Lifecycle Value Analysis
-- Author: Koustav Ghosh | MySQL

-- ============================================================
-- YoY. How is year-on-year sales revenue growing across hybrid models?
-- ============================================================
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

-- ============================================================
-- Q1. Which hybrid models generate the highest lifetime profit per vehicle?
-- ============================================================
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

-- ============================================================
-- Q2. Which hybrid types deliver the best revenue-to-risk ratio?
-- ============================================================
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

-- ============================================================
-- Q3. Which models create the most downstream revenue?
-- ============================================================
SELECT vm.model_name, COUNT(DISTINCT p.purchase_id) AS vehicles,
    ROUND(SUM(sr.service_cost),2) AS total_service_revenue,
    ROUND(AVG(sr.service_cost), 2) AS avg_service_ticket,
    ROUND(SUM(sr.service_cost) / COUNT(DISTINCT p.purchase_id),2) AS service_revenue_per_vehicle
FROM purchases AS p INNER JOIN vehicle_models AS vm ON p.model_id = vm.model_id
    INNER JOIN service_records sr ON p.purchase_id = sr.purchase_id
GROUP BY vm.model_name
ORDER BY service_revenue_per_vehicle DESC;

-- ============================================================
-- Q4. Which hybrid models retain value best?
-- ============================================================
SELECT vm.model_name, COUNT(r.resale_id) AS resold_units,
    ROUND(AVG(p.on_road_price),2) AS avg_purchase_price,
    ROUND(AVG(r.resale_value),2) AS avg_resale_price,
    CONCAT(ROUND(AVG(r.resale_value / p.on_road_price) * 100, 2), "%") AS resale_retention_percent
FROM resale_data AS r INNER JOIN purchases AS p ON r.purchase_id = p.purchase_id
    INNER JOIN vehicle_models AS vm ON p.model_id = vm.model_id
GROUP BY vm.model_name
HAVING resold_units > 50
ORDER BY resale_retention_percent DESC;

-- ============================================================
-- Q5. Which customer segments make hybrids truly profitable?
-- ============================================================
SELECT c.income_band, COUNT(p.purchase_id) AS vehicles,
    ROUND(AVG(p.on_road_price),2) AS avg_price,
    ROUND(AVG(IFNULL(r.resale_value,0)), 2) AS avg_resale,
    ROUND(AVG(p.on_road_price + IFNULL(r.resale_value,0)), 2) AS revenue_per_customer
FROM purchases AS p INNER JOIN customers AS c ON p.customer_id = c.customer_id
    LEFT JOIN resale_data r ON p.purchase_id = r.purchase_id
GROUP BY c.income_band
ORDER BY revenue_per_customer DESC;

-- ============================================================
-- Q6. Which hybrid models drive multi-car lifetime value?
-- ============================================================
SELECT vm.model_name, COUNT(DISTINCT p.customer_id) AS unique_buyers,
    COUNT(p.purchase_id) AS total_purchases,
    COUNT(p.purchase_id) / COUNT(DISTINCT p.customer_id) AS purchases_per_customer
FROM purchases AS p INNER JOIN vehicle_models AS vm ON p.model_id = vm.model_id
GROUP BY vm.model_name
HAVING unique_buyers > 100
ORDER BY purchases_per_customer DESC;
