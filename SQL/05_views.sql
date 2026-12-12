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

