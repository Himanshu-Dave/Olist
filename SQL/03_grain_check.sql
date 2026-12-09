--Grain check
--Grain = what one row represents.

-- order_items: one row per item in an order. Key = (order_id, order_item_id); verified unique in 02_integrity_checks.sql (0 duplicates)
-- order_payments: one row per payment line of an order. Key = (order_id, payment_sequential); verified unique in 02_integrity_checks.sql (0 duplicates)
-- order_reviews: one row per review. review_id alone repeats, so the key is (review_id, order_id); verified in 02_integrity_checks.sql
-- customers: one row per order's customer record (99441 rows = 99441 distinct customer_id). The person is customer_unique_id (96096 people), so one person can have several rows


-----Checking what one row represents.------------------
SELECT 
COUNT(DISTINCT(order_id)) AS Orders,
COUNT(*) AS Total_rows
FROM orders;

--orders: one row represent one order. Key = order_id. Orders = Total_rows = 99441.


SELECT 
COUNT(DISTINCT(product_id)) AS prodcuts,
COUNT(*) AS Total_rows
FROM products;

--products: one row represent one product. Prodcuts = Total_rows = 32951.


SELECT 
COUNT(DISTINCT(seller_id)) AS sellers,
COUNT(*) AS Total_rows
FROM sellers;

--sellers: one row represent one seller. Sellers = Total_rowws = 3095.


SELECT 
COUNT(DISTINCT(product_category_name)) AS prodcuts_cat,
COUNT(*) AS Total_rows
FROM product_category_name_translation;

--product_category_name_translation: one row per product category (Portuguese name and English name). Prodcuts_cat = Total_rows = 71.

SELECT 
COUNT(DISTINCT(geolocation_zip_code_prefix)) as zip_code,
COUNT(*) AS Total_rows
FROM geolocation;

--geolocation: total rows are 1000163 and distinct zip codes are 19015. Geolocation_zip_code_prefix isn't key in this table. 


SELECT 
geolocation_zip_code_prefix,
geolocation_lat,
geolocation_lng,
COUNT(*) AS n
FROM geolocation
GROUP BY geolocation_zip_code_prefix,geolocation_lat,geolocation_lng
HAVING COUNT(*) > 1;

--geolocation: result non zero, means commbinations of geolocation_zip_code_prefix,geolocation_lat,geolocation_lng cannot work as a distinct key in this table.

SELECT 
geolocation_zip_code_prefix,
geolocation_lat,
geolocation_lng,
geolocation_city,
geolocation_state,
COUNT(*) AS n
FROM geolocation
GROUP BY geolocation_zip_code_prefix,geolocation_lat,geolocation_lng,geolocation_city,geolocation_state
HAVING COUNT(*) > 1;

--geolocation: result non zero, means no combinations of column can work as distinct key for this table, and this table has duplicated rows.
SELECT
SUM(n-1) as Duplicated_rows
FROM(
	SELECT 
	geolocation_zip_code_prefix,
	geolocation_lat,
	geolocation_lng,
	geolocation_city,
	geolocation_state,
	COUNT(*) AS n
	FROM geolocation
	GROUP BY geolocation_zip_code_prefix,geolocation_lat,geolocation_lng,geolocation_city,geolocation_state
	HAVING COUNT(*) > 1
)t;

--result - 262010 total duplicated rows in this table (did summision on n-1 cause if n = 3 then it means 2 rows are duplicates for that entry.
--But in my python files, the duplicated rows are 261831, the error occurs because of rounding off. When I rounded off to 6 decimal places in 
--my python file, I got the same result (262010). So this difference in values only occure due to rounding off.

--Moving on, FAN-OUT CHECKS (part B)
-- How many rows does one order become in each related table?


SELECT
    COUNT(order_id) as Multi_reviw_orders
FROM(
        SELECT 
        o.order_id,
        COUNT(order_item_id) as reviews
        FROM orders o
        LEFT JOIN order_items oi
	        ON oi.order_id = o.order_id
        GROUP BY o.order_id
        HAVING COUNT(order_item_id) > 1
)t
--result - 9803 

SELECT
    COUNT(order_id) as Multi_reviw_orders
FROM(
        SELECT 
        o.order_id,
        COUNT(payment_sequential) as reviews
        FROM orders o
        LEFT JOIN order_payments op
	        ON op.order_id = o.order_id
        GROUP BY o.order_id
        HAVING COUNT(payment_sequential) > 1
)t
--result - 2961

SELECT
    COUNT(order_id) as Multi_reviw_orders
FROM(
        SELECT 
        o.order_id,
        COUNT(review_id) as reviews
        FROM orders o
        LEFT JOIN order_reviews orv
	        ON orv.order_id = o.order_id
        GROUP BY o.order_id
        HAVING COUNT(review_id) > 1
)t

--result - 547



SELECT
COUNT(CASE WHEN items = 0 THEN 1 ELSE NULL END) as zero_items,
COUNT(CASE WHEN items = 1 THEN 1 ELSE NULL END) as one_item,
COUNT(CASE WHEN items = 2 THEN 1 ELSE NULL END) as two_items,
COUNT(CASE WHEN items >= 3 THEN 1 ELSE NULL END) as three_plus_items
FROM(
	SELECT 
	o.order_id,
	COUNT(order_item_id) as items
	FROM orders o
	LEFT JOIN order_items ot
		ON ot.order_id = o.order_id
	GROUP BY o.order_id
)t;

--used order by to find out maximum no. of items any order had, didnt show that order by query here(it was just one line after group by).
--This is how rows will multiple when joining these 2 tables on order_id.
---- result: 0 items: 775 | 1 item: 88863 | 2 items: 7516 | 3+ items: 2287 | max items in one order: 21

SELECT COUNT(*) AS multi_seller_orders
FROM (
    SELECT order_id
    FROM order_items
    GROUP BY order_id
    HAVING COUNT(DISTINCT seller_id) > 1
) t;
-- result: 1278 orders have more than one seller

SELECT 
    CASE
        WHEN payments_done = 0 THEN '0'
        WHEN payments_done = 1 THEN '1'
        WHEN payments_done = 2 THEN '2'
        WHEN payments_done >= 3 THEN '3+'
     END AS Payments_done,
    COUNT(*) AS Orders
FROM(
    SELECT 
        o.order_id,
        COUNT(payment_sequential) as payments_done
    FROM orders o
    LEFT JOIN order_payments op
	    ON op.order_id = o.order_id
    GROUP BY o.order_id
)t
GROUP BY (CASE
            WHEN payments_done = 0 THEN '0'
            WHEN payments_done = 1 THEN '1'
            WHEN payments_done = 2 THEN '2'
            WHEN payments_done >= 3 THEN '3+'
        END)
ORDER BY payments_done;
-- result: 0 payments: 1 | 1 payment: 96479 | 2 payments: 2382 | 3+: 579
--This is how rows will multiple when adding these 2 tables on order_id, some order_ids will be repeated as the payments corresponding to that order id is more than one.
--2 payments could means some amount was paid by card and some via coupens, etc.
--This gives payments per order (used payment_sequential for counting cause orderr id and payment_sequential makes composite key for this table as proved in integrity check).


SELECT reviews_per_order, COUNT(*) AS orders
FROM (
    SELECT o.order_id, COUNT(orv.review_id) AS reviews_per_order
    FROM orders o
    LEFT JOIN order_reviews orv ON orv.order_id = o.order_id
    GROUP BY o.order_id
) t
GROUP BY reviews_per_order
ORDER BY reviews_per_order;

-- result: 0 reviews: 768 | 1 review: 98126 | 2 reviews: 543 | 3 reviews: 4
-- RULE: when an order has several reviews, keep the most recent one (latest
-- review_creation_date, ties broken by review_answer_timestamp). Orders with no
-- review keep a NULL score and are left out of review analysis.


--Creating a derived work table for orders paid total and item total analysis. Plan to turn it into view in further steps.
DROP TABLE IF EXISTS order_totals;

SELECT
    o.order_id,
    pp.paid_total,
	itp.item_total,
    pp.paid_total - itp.item_total AS diff 
INTO order_totals
FROM orders o
LEFT JOIN (
    SELECT order_id, SUM(price + freight_value) AS item_total
    FROM order_items
    GROUP BY order_id
) itp ON itp.order_id = o.order_id
LEFT JOIN (
    SELECT order_id, SUM(payment_value) AS paid_total
    FROM order_payments
    GROUP BY order_id
) pp ON pp.order_id = o.order_id;
-- one row per order (99441 rows). item_total is NULL for orders without items,
-- paid_total is NULL for the order without payments. Items and payments are aggregated
-- beforee joining, so no fan-out.

-- orders that can be compared: they have both items and payments (remember we found some orders without any items, so this query is for that).
SELECT COUNT(*) AS orders_compared
FROM order_totals
WHERE item_total IS NOT NULL AND paid_total IS NOT NULL;
-- result: 98665

SELECT 
*
FROM order_totals 
WHERE item_total != paid_total
ORDER BY diff DESC;
--> Highest difference is 51.62 paid less and 182.81 paid extra.
/*
SELECT *
FROM order_payments
WHERE order_id = 'ce6d150fb29ada17d2082f4847107665';

SELECT *
FROM order_items
WHERE order_id = 'ce6d150fb29ada17d2082f4847107665';
This order id corresponds to when there was 182.81 paid extra, payment type was credit card with 10 installments
*/

/*
SELECT *
FROM order_payments
WHERE order_id = '262118ce178bb3e4590a3adcf6d62e6b';

SELECT *
FROM order_items
WHERE order_id = '262118ce178bb3e4590a3adcf6d62e6b';
This order id corresponds to when there was 51.62 paid less, payment type was credit card with 5 installments
*/
SELECT 
COUNT(order_id) AS Unequal_payments
FROM order_totals
WHERE item_total != paid_total;
---> this give 576


SELECT 
COUNT(order_id) AS Unequal_payments
FROM order_totals
WHERE ABS(item_total-paid_total) > 0.01;
--> result: 303 orders differ by more than 1 cent.
--The other 273 of the 576 differ by exactly 1 cent, which is rounding noise.

SELECT 
COUNT(order_id) AS Unequal_payments
FROM order_totals
WHERE item_total-paid_total > 0;
--> 209 are the payments where the paid amount is less than item total value.


SELECT 
COUNT(order_id) AS Unequal_payments
FROM order_totals
WHERE item_total-paid_total < 0;
--> 367 are payments where the paid amount is greater than item total value.

-- size buckets
SELECT
    CASE
        WHEN ABS(diff) = 0.01 THEN '1 cent'
        WHEN ABS(diff) <= 1   THEN 'up to 1'
        WHEN ABS(diff) <= 10  THEN '1 to 10'
        ELSE 'over 10'
    END AS diff_bucket,
    COUNT(*) AS orders
FROM order_totals
WHERE diff <> 0
GROUP BY
    CASE
        WHEN ABS(diff) = 0.01 THEN '1 cent'
        WHEN ABS(diff) <= 1   THEN 'up to 1'
        WHEN ABS(diff) <= 10  THEN '1 to 10'
        ELSE 'over 10'
    END
ORDER BY MIN(ABS(diff));
/* result: 
1 cent -> 273
up to 1 -> 54 (more than 1 cent and up to 1 unit.
1 to 10	-> 151
over 10	-> 98
*/

-- CONCLUSION : 98665 orders have both items and payments. 367 paid more than items, 209 paid less.
-- 576 (~0.6%) differ at all; 273 of those differ by exactly 1 cent (rounding noise);
-- 303 (~0.3%) differ by more than 1 cent, 1 cent -> 273, up to 1 -> 54, 1 to 10 -> 151, over 10 -> 98.
-- Reason not investigated (possible installment interest or vouchers).
-- DECISION: revenue = item price + freight (order_items). The payments table is used
-- only for payment-mix analysis (Q10 of questions).


-- Now, fan-out damage. What happens if items are joined straight to payments?

--a. True total price and item rows (no join)
SELECT
    COUNT(*) AS item_rows,
    SUM(price) AS true_total_price
FROM order_items;
-- result: item_rows = 112650, true_total_price = 13591643.70

--b. Naive join: items joined directly to payments, nothing aggregated first
SELECT
    COUNT(*) AS joined_rows,
    SUM(oi.price) AS inflated_total_price
FROM order_items oi
JOIN order_payments op
    ON op.order_id = oi.order_id;
-- result: joined_rows = 117601, inflated_total_price = 14209115.34

--c. The damage in one result
SELECT
    t.true_total_price,
    j.inflated_total_price,
    j.inflated_total_price - t.true_total_price AS overcount,
    CAST(100.0 * (j.inflated_total_price - t.true_total_price)
         / t.true_total_price AS decimal(6,2)) AS overcount_pct,
    j.joined_rows - t.item_rows AS extra_rows
FROM (SELECT COUNT(*) AS item_rows, SUM(price) AS true_total_price
      FROM order_items) t
CROSS JOIN (SELECT COUNT(*) AS joined_rows, SUM(oi.price) AS inflated_total_price
            FROM order_items oi
            JOIN order_payments op ON op.order_id = oi.order_id) j;
-- result: overcount = 617471.64 (4.54%), extra_rows = 4951

-- CONCLUSION (check 6): joining order_items to order_payments without aggregating first
-- repeats each item once per payment row of its order, so total price is inflated by 4.54%
-- and the row count grows by 4951. Therefore items, payments and reviews are
-- always aggregated to one row per order before they are joined.

-- PART B SUMMARY (out of 99441 orders)
-- Multi-item orders: 9803  | Multi-seller orders: 1278 
-- Multi-payment orders: 2961 | Multi-review orders: 547
-- Revenue: order value = price + freight; category revenue uses price only.
-- Reviews: reduced to one row per order before joining (rule above).





