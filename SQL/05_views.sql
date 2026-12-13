--Creating views which will help in analysis

--1st
--vw_order_review (one row per order)
--Reduce order_reviews to one row per order. Rule: keep the latest review (latest review_answer_timestamp, ties by review_id).
--Creating a review count column to keep the information about orders with multiple reviews.
GO
CREATE OR ALTER VIEW vw_order_review
AS
SELECT 
	review_id,
	order_id,
	review_score,
	review_creation_date,
	review_answer_timestamp,
	review_counter
FROM(
	SELECT 
		*,
		ROW_NUMBER() OVER(PARTITION BY order_id ORDER BY review_answer_timestamp DESC,review_id) AS rn,
		COUNT(*) OVER(PARTITION BY order_id) AS review_counter 
	FROM order_reviews
)t
WHERE rn = 1
GO
--Test
SELECT COUNT(*) AS rows_in_view, COUNT(DISTINCT order_id) AS distinct_orders
FROM vw_order_review;
-- result: 98673 and 98673, correct.

SELECT COUNT(*) AS multi_review_orders
FROM vw_order_review
WHERE review_counter > 1;
-- result: 547, correct.

--2nd
--vw_order_revenue
--One row per order, we'll have item count, seller count, price total, freight total and order total value.
GO
CREATE OR ALTER VIEW vw_order_revenue
AS
SELECT 
	order_id,
	COUNT(DISTINCT(order_item_id)) AS item_count,
	COUNT(DISTINCT(seller_id)) AS seller_count,
	SUM(price) AS order_price,
	SUM(freight_value) AS order_freight,
	SUM(price+freight_value) AS order_total_value
FROM order_items
GROUP BY order_id
GO

--Test

SELECT COUNT(*) AS rows_in_view, COUNT(DISTINCT order_id) AS distinct_orders FROM vw_order_revenue;
-- result: 98666 and 98666, correct

SELECT SUM(order_price), SUM(order_freight), SUM(order_total_value) FROM vw_order_revenue;
-- result: 13591643.70, 2251909.54, 15843553.24, correct

--3rd
--vw_order_payments
--one row per order, we'll have order_id, paid total, payment_rows (how many rows a order has in payemmt),
--payment_type_count (how many types of different payment method used to do one payment), max_installments, 
--primary_payment_type (type with which maximum amount was paid, tie breaker patmeny_sequential)
GO
CREATE OR ALTER VIEW vw_order_payments
AS
SELECT 
	a.order_id,
	a.paid_total,
	a.payment_rows,
	a.payment_type_count,
	a.max_installments,
	b.payment_type AS primary_payment_type
FROM(
	SELECT 
		order_id,
		SUM(payment_value) AS paid_total,
		COUNT(*) AS payment_rows,
		COUNT(DISTINCT(payment_type)) AS payment_type_count,
		MAX(payment_installments) AS max_installments
	FROM order_payments
	GROUP BY order_id
)a
JOIN(
	SELECT
		order_id,
		payment_type,
		ROW_NUMBER() OVER(PARTITION BY order_id ORDER BY payment_value DESC, payment_sequential) AS rn
	FROM order_payments
)b
ON a.order_id = b.order_id AND b.rn = 1
GO

--tests
SELECT COUNT(*) AS rows_in_view, COUNT(DISTINCT order_id) AS distinct_orders
FROM vw_order_payments;
-- result: 99440 and 99440, correcct

SELECT SUM(paid_total) AS total_paid, SUM(payment_rows) AS total_rows
FROM vw_order_payments;
-- result: 16008872.12, and total_rows equal to SELECT COUNT(*) FROM order_payments, whic is 103886, correct.

SELECT COUNT(*) AS multi_payment_orders
FROM vw_order_payments
WHERE payment_rows > 1;
-- result: the same count as your Part B payments distribution (orders with 2+ payment rows), which is 2961, correct.

SELECT COUNT(*) AS null_primary_type
FROM vw_order_payments
WHERE primary_payment_type IS NULL;
-- result: 0, correct.

--4th
--vw_order_clean
--One row per order, only orders with order status delivered and order_delivered_customer_date is not null.
--Columns would be order_id, customer_id, those five timestamps, delayed days (gap between estimated and delivered time, possitive means it was late),
--delivery days (time from purchase to customer delivery), is_late (1 if it delivered after estimated date else 0)
--Stage durations: purchase to approval, approval to carrier, carrier to customer,has_date_anomaly: 1 for the orders that break rule 4.2 or 4.3 in data checks.

GO
CREATE OR ALTER VIEW vw_order_clean
AS
SELECT
	order_id,
	customer_id,
	order_purchase_timestamp,
	order_approved_at,
	order_delivered_carrier_date,
	order_delivered_customer_date,
	order_estimated_delivery_date,

	DATEDIFF(DAY, CONVERT(DATE,order_purchase_timestamp) , CONVERT(DATE,order_delivered_customer_date)) AS delivery_days,
	DATEDIFF(DAY, CONVERT(DATE,order_estimated_delivery_date) , CONVERT(DATE,order_delivered_customer_date)) AS delayed_days,

	CASE WHEN CONVERT(DATE,order_delivered_customer_date) > CONVERT(DATE,order_estimated_delivery_date) THEN 1 ELSE 0 END AS is_late,

	DATEDIFF(DAY, CONVERT(DATE,order_purchase_timestamp) , CONVERT(DATE,order_approved_at)) AS purchase_to_approval,

	CASE WHEN order_approved_at <= order_delivered_carrier_date
		THEN DATEDIFF(DAY, CONVERT(DATE, order_approved_at), CONVERT(DATE, order_delivered_carrier_date)) END AS approval_to_carrier,
	CASE WHEN order_delivered_carrier_date <= order_delivered_customer_date
		THEN DATEDIFF(DAY, CONVERT(DATE, order_delivered_carrier_date), CONVERT(DATE, order_delivered_customer_date)) END AS carrier_to_customer,

	CASE WHEN order_approved_at > order_delivered_carrier_date OR order_delivered_carrier_date > order_delivered_customer_date THEN 1 ELSE 0 END AS has_date_anomaly

FROM orders
WHERE order_status = 'delivered' AND order_delivered_customer_date IS NOT NULL
GO
--For approval_to_carrier and carrier_to_customer, we needed case when statements to avoid getting negative values because these 2 
--have some date anomalies as checked in 4.2 and 4.3 in data checks. Needn't do this for purchase_to_approval because it has not anomalies
--so it won't return negative answer.


--Tests
SELECT COUNT(*) AS rows_in_view, COUNT(DISTINCT order_id) AS distinct_orders FROM vw_order_clean;
-- result: 96470 and 96470, correct.

SELECT COUNT(*) FROM vw_order_clean WHERE delayed_days IS NULL OR is_late IS NULL;
-- result: 0, correct.

SELECT COUNT(*) FROM vw_order_clean
WHERE (is_late = 1 AND delayed_days <= 0) OR (is_late = 0 AND delayed_days > 0);
-- result: 0 (is_late agrees with delayed_days), correct.

SELECT COUNT(*) FROM vw_order_clean WHERE approval_to_carrier < 0 OR carrier_to_customer < 0;
-- result: 0, correct.








