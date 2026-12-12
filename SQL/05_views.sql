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
WHERE rn = 1;

--Test
SELECT COUNT(*) AS rows_in_view, COUNT(DISTINCT order_id) AS distinct_orders
FROM vw_order_review;
-- result: 98673 and 98673, correct.

SELECT COUNT(*) AS multi_review_orders
FROM vw_order_review
WHERE review_counter > 1;
-- result: 547, correct.









