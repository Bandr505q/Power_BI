-- From here: all the queries belong to the project I built during my learning journey at Tuwaiq Academy.
-------------------------------------------------------------------------------------------------------------------------


--### 1) 2017 Brand Revenue Leaderboard (Top 3)
--**Task:** Return the **top 3 brands** by **net revenue** in calendar year **2017**.
--Include: `brand_name`, `net_revenue`.
--Rules:
--   Revenue = `SUM(quantity * list_price * (1 - discount))`
--   Only **Completed** orders (`order_status = 4`)
--   Break ties fairly (e.g., include all tied for 3rd), and sort by revenue desc.
--**You’ll need:** multi-table JOINs (`order_items` → `orders` → `products` → `brands`),
--date filtering on `order_date`, computed expression with discount, `GROUP BY` + `HAVING`,
--and a top-N strategy without windows (e.g., `TOP WITH TIES` or `TOP 3` with careful tie handling).

--Answer:
USE BikeStores;
GO

select top 3 brand_name, SUM(quantity * soi.list_price * (1 - discount)) as net_revenue
from sales.order_items as soi join sales.orders as so on soi.order_id= so.order_id
join production.products as pp on  soi.product_id= pp.product_id
join production.brands as pb on pp.brand_id = pb.brand_id
where so.order_status = 4 and year (so.order_date) = 2017
group by pb.brand_name
order by net_revenue desc


--### 2) Category-Diverse Customers (2017)
--**Task:** List customers who purchased from **≥ 3 distinct categories** in **2017** (completed orders only).
--Include: `customer_id`, customer full name, `distinct_category_count`.
--Sort by `distinct_category_count` desc, then name.
--**You’ll need:** multi-join (`orders` → `order_items` → `products` → `categories`), `COUNT(DISTINCT ...)`,
--date filter on `order_date`, `GROUP BY`, and a `HAVING` threshold.

--Answer:

select sc.customer_id, concat (sc.first_name, ' ', sc.last_name) as customer_name, count(distinct pc.category_id) as dcc
from sales.customers sc join sales.orders as so on sc.customer_id = so.customer_id
join sales.order_items as soi on so.order_id = soi.order_id
join production.products as pp on soi.product_id = pp.product_id
join production.categories as pc on pp.category_id = pc.category_id
where so.order_status = 4 and  year (so.order_date) = 2017
group by sc.customer_id, sc.first_name, sc.last_name
having count(distinct pc.category_id) >= 3


--### 3) Late Shipments by Product (2016)
--**Task: Find products with **late shipments** in **2016** where `shipped_date > required_date` (completed orders only).
--Return: `product_id`, `product_name`, `late_orders_count`, and `max_delay_days`
--(largest `DATEDIFF(day, required_date, shipped_date)` for that product).
--Order by `late_orders_count` desc, then `max_delay_days` desc.
--**You’ll need:** JOINs (`orders` ↔ `order_items` ↔ `products`), date comparisons & `DATEDIFF`,
--filtered WHERE, `GROUP BY`, aggregate math, and ordering.

--Answer:

select pp.product_id, pp.product_name, count(distinct so.order_id) as loc,
max(datediff(day, so.required_date, so.shipped_date)) as mdd
from sales.orders as so join sales.order_items as soi on so.order_id = soi.order_id
join production.products as pp on soi.product_id = pp.product_id
where  so.order_status = 4 and year (so.order_date) = 2016 and so.shipped_date > so.required_date
group by pp.product_id, pp.product_name
order by loc desc


--### 4) Manager Roll-ups (Team Size & Sales in 2017)
--**Task:** For each **manager** (a staff member who has direct reports), show:
--`manager_id`, `manager_name`
--`direct_reports_count`
--`team_net_revenue_2017` = sum of **completed** orders in 2017 handled by the **manager’s direct reports**,
--using `quantity * list_price * (1 - discount)`.
--**You’ll need:** **self-join** on `sales.staffs` via `manager_id`, JOIN to `orders` (by `staff_id`)
--and then `order_items`, date filtering, `GROUP BY`. Consider `active` flag if you want to limit to active staff.

--Answer:

select ms.staff_id as manager_id, concat(ms.first_name, ' ', ms.last_name) as manager_name,
count(distinct s.staff_id) as drc, sum(oi.quantity * oi.list_price * (1 - oi.discount)) as team_net_revenue
from sales.staffs as ms join sales.staffs as s on s.manager_id = ms.manager_id
join sales.orders as o on o.staff_id = s.staff_id
join sales.order_items as oi on o.order_id = oi.order_id
where o.order_status = 4 and year(o.order_date) = 2017
group by ms.staff_id, ms.first_name, ms.last_name


--### 5) Stock vs. Demand Gap (All Time)
--**Task:** Identify any `product_id` where **total ordered quantity** (all time, across all stores)
--**exceeds total on-hand stock** recorded in `production.stocks` (sum across stores).
--Return: `product_id`, `product_name`, `total_ordered_qty`, `total_stock_qty`,
--`shortfall` = `total_ordered_qty - total_stock_qty` (only rows where `shortfall > 0`).
--Sort by `shortfall` desc.
--**You’ll need:** aggregations from `order_items`, a separate aggregation from `production.stocks`,
--then **JOIN** or **subquery**/**CTE** to compare, plus `HAVING` on the computed shortfall.

--Answer:

select p.product_id, p.product_name, sum(oi.quantity) as total_ordered_qty,
coalesce(sum(s.quantity), 0) as total_stock_qty, sum(oi.quantity) - coalesce(sum(s.quantity), 0) as shortfall
from sales.order_items as oi join production.products p on oi.product_id = p.product_id
left join production.stocks s on oi.product_id = s.product_id
group by p.product_id, p.product_name
having sum(oi.quantity) - coalesce(sum(s.quantity), 0) > 0
order by shortfall desc



-------------------------------------------------------------------------------------------------------------------------
--  This section contains the queries I analyzed to build the Power BI reports and dashboards.
-------------------------------------------------------------------------------------------------------------------------
WITH s AS (
  SELECT
    oi.order_id, o.customer_id,
    oi.quantity,
    oi.list_price,
    oi.discount,
    CAST(oi.quantity * oi.list_price * (1 - oi.discount) AS decimal(18,2)) AS net_amount,
    o.order_date
  FROM sales.order_items oi
  JOIN sales.orders o ON o.order_id = oi.order_id
)
SELECT
  CAST(SUM(net_amount) AS decimal(18,2)) AS total_revenue,
  COUNT(DISTINCT order_id)               AS orders_count,
  SUM(quantity)                          AS items_sold,
  COUNT(DISTINCT customer_id)            AS customers_count,
  MIN(order_date)                        AS first_order_date,
  MAX(order_date)                        AS last_order_date
FROM s;

-------------------------------------------------------------------------------------------------------------------------

SELECT
  FORMAT(o.order_date,'yyyy-MM') AS yyyymm,
  CAST(SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS decimal(18,2)) AS revenue
FROM sales.orders o
JOIN sales.order_items oi ON oi.order_id = o.order_id
GROUP BY FORMAT(o.order_date,'yyyy-MM')
ORDER BY yyyymm;
-------------------------------------------------------------------------------------------------------------------------
SELECT TOP (10)
  p.product_name,
  SUM(oi.quantity) AS qty_sold,
  CAST(SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS decimal(18,2)) AS revenue
FROM sales.order_items oi
JOIN production.products p ON p.product_id = oi.product_id
GROUP BY p.product_name
ORDER BY revenue DESC, qty_sold DESC;
-------------------------------------------------------------------------------------------------------------------------
SELECT
  c.category_name,
  CAST(SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS decimal(18,2)) AS revenue
FROM sales.order_items oi
JOIN production.products p    ON p.product_id  = oi.product_id
JOIN production.categories c  ON c.category_id = p.category_id
GROUP BY c.category_name
ORDER BY revenue DESC;
-------------------------------------------------------------------------------------------------------------------------
SELECT
  s.store_name,
  s.city,
  CAST(SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS decimal(18,2)) AS revenue
FROM sales.order_items oi
JOIN sales.orders o ON o.order_id = oi.order_id
JOIN sales.stores s ON s.store_id = o.store_id
GROUP BY s.store_name, s.city
ORDER BY revenue DESC;
-------------------------------------------------------------------------------------------------------------------------
