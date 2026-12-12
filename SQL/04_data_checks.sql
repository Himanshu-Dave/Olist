--Data Checks
--Check 1: Orders per month, then orders per years distributed in months

SELECT
    MONTH(order_purchase_timestamp) AS purchase_month,
    COUNT(CASE WHEN YEAR(order_purchase_timestamp) = 2016 THEN 1 END) AS Orders_2016,
    COUNT(CASE WHEN YEAR(order_purchase_timestamp) = 2017 THEN 1 END) AS Orders_2017,
    COUNT(CASE WHEN YEAR(order_purchase_timestamp) = 2018 THEN 1 END) AS Orders_2018
FROM orders
GROUP BY MONTH(order_purchase_timestamp)
ORDER BY purchase_month;


--Checking range of dates
SELECT
    MIN(order_purchase_timestamp) AS first_date,
    MAX(order_purchase_timestamp) AS last_date
FROM orders
--result:- first date = 2016-09-04, last date = 2018-10-17 
--September 4th 2016 is the first day and october 17th 2018 is the last.


--Purchase dates
SELECT
    YEAR(order_purchase_timestamp) AS purchase_year,
    MONTH(order_purchase_timestamp) AS purchase_month,
    MIN(DAY(order_purchase_timestamp)) AS first_day_of_month,
    MAX(DAY(order_purchase_timestamp)) AS last_day_of_month
FROM orders
GROUP BY YEAR(order_purchase_timestamp),MONTH(order_purchase_timestamp)
ORDER BY YEAR(order_purchase_timestamp),MONTH(order_purchase_timestamp)
/*
Purpose: find incomplete months at both ends of the data (affects Q1 trend and seasonality).
result 
(columns: month | orders 2016 | orders 2017 | orders 2018):
            1	        0	        800	        7269
            2	        0	        1780	    6728
            3	        0	        2682	    7211
            4	        0	        2404	    6939
            5	        0	        3700	    6873
            6	        0	        3245    	6167
            7	        0	        4026    	6292
            8	        0	        4331    	6512
            9           4	        4285    	16
            10	        324	        4631	    4
            11	        0	        7544	    0
            12	        1	        5673    	0 
-- Totals: 2016 = 329, 2017 = 45101, 2018 = 54011; sum = 99441 = all orders.
-- result: 2016 has orders only in Sep (4), Oct (324) and Dec (1), nothing in Nov.
--         2018 has 16 orders in Sep and 4 in Oct, so the data effectively ends in Aug 2018.
-- meaning: trend analysis uses Feb 2017 to Aug 2018 (19 months). 2016 and Sep-Oct 2018 are excluded.
--          Seasonality (2017 vs 2018) can only be compared for Jan-Aug. Nov 2017 is the highest month
--          (7544), but with no Nov 2018 in the data it can't be called a repeating pattern.
-- note: Jan 2017 (800) is low
*/

--Checking jan 2017

SELECT 
DAY(order_purchase_timestamp) AS Day_of_jan,
COUNT(order_id) AS orders
FROM orders
WHERE YEAR(order_purchase_timestamp) = 2017 AND MONTH(order_purchase_timestamp) = 1
GROUP BY DAY(order_purchase_timestamp)
ORDER BY DAY(order_purchase_timestamp)
/*
RESULT:- 
Day_of_jan    orders
5	            32
6	            4
7	            4
8	            6
9	            5
10	            6
11	            12
12	            13
13	            12
14	            18
15	            14
16	            19
17	            32
18	            33
19	            29
20	            29
21	            24
22	            31
23	            39
24	            40
25	            63
26	            86
27	            62
28	            29
29	            35
30	            53
31	            70

Jan 2017 is out of trend analysis beacuse it seems like a ramp up month. First order on 5th,
4-6 orders a day until Jan 10.
*/


--Check 2: Checking orders based on status

SELECT 
    COUNT(order_id) AS orders,
    order_status
FROM orders
GROUP BY order_status
ORDER BY COUNT(order_id) DESC

--Result:- 96478 (approx 96k out of 99441 total orders) are delivered, 97.02% are delieverd. 
--1107 shipped (1.11%), 625 canceled (0.62%), 609 unavailable (0.61%), 314 invoiced (0.31%), 301 processing (.3%), 
--5 created (0.005%) and 2 approved (0.002%).
--Checking weather the delievery status (apart from "delievered") cluster at the end month of when the 
--data was collected, that'll around 2018 august-september, as that's are end point of data as checked above.

SELECT 
    COUNT(order_id) AS orders,
    order_status
FROM orders
WHERE YEAR(order_purchase_timestamp) = 2018 AND MONTH(order_purchase_timestamp) > 6
GROUP BY order_status
ORDER BY COUNT(order_id) DESC;

SELECT 
    COUNT(order_id) AS orders,
    order_status
FROM orders
WHERE YEAR(order_purchase_timestamp) = 2018 AND MONTH(order_purchase_timestamp) > 7
GROUP BY order_status
ORDER BY COUNT(order_id) DESC;

-- check: in-flight statuses are NOT concentrated at the end of the data. Jul-Oct 2018 holds 12.9%
-- of all orders but only 9.8% of shipped and 11.5% of invoiced orders. So, data isn't clustered at the end.

SELECT *
FROM orders
WHERE order_status = 'created' OR order_status = 'approved'

--No different Trend observed

--Check 3: Checking nulls across order status

SELECT
    order_status,
    COUNT(CASE WHEN order_approved_at IS NULL THEN 1 END) AS nulls_in_approved_at,
    COUNT(CASE WHEN order_delivered_carrier_date IS NULL THEN 1 END) AS nulls_in_delivered_carrier,
    COUNT(CASE WHEN order_delivered_customer_date IS NULL THEN 1 END) AS nulls_in_delivered_customer
FROM orders
GROUP BY order_status
ORDER BY order_status

--result: All three (approved_at, delivered_carrier, delivered_customers) have exxcatly 5 nulls in "created" category, which is equal to total orders in "created" category,
--delivered_carrier, delivered_customers have 2 nulls in both when order_status is "approved" (zero nulls in approved at), most nulls are in cancelled (141,550,619), which make sense across three,
--like some orders where cancelled before they were approved (141), some were cancelled before they were delievered to carrier (550) and other (619) were canlled before delivery, which is almost equal
-- to 625 total cancelled orders. We will look for orders which were canceled after delivery at customer. 0,0,1107 nulls in shipped category, which makes comeplete sense as total shipped orders are 1107 
--and shipped means other has left specific carrier. 0,609,609 in unavaliable ccategory , which is equal to total unavailable orders (609), makes compelete sense,probably because as the order was approved but wasn't found at
--carrier. Same for invoice (314 total) 0,314,314 and processing (301 total) 0,301,301. Some odd results are in delivery category, 14,2,8, those 8 will be excluded while creating orders_clean, because this view will be
--used to compute delay



--Check 4: Checking impossible dates.
--4.1: purchase time and approved at
SELECT
    COUNT(order_id) AS orders_with_impossible_dates
FROM orders
WHERE order_purchase_timestamp > order_approved_at;
--result: 0 orders

--4.2: approved at and deliveret at carrier
SELECT
    COUNT(order_id) AS orders_with_impossible_dates
FROM orders
WHERE order_approved_at > order_delivered_carrier_date;
--result: 1359 orders, stage durations set to NULL and flagged for these orders, they stay in all other analysis.

--4.3: deliveret at carrier and deliveret at customer
SELECT
    COUNT(order_id) AS orders_with_impossible_dates
FROM orders
WHERE order_delivered_carrier_date > order_delivered_customer_date;
--result: 23 orders, stage durations set to NULL and flagged for these orders, they stay in all other analysis.

--4.4: purchase time and deliveret at customer
SELECT
    COUNT(order_id) AS orders_with_impossible_dates
FROM orders
WHERE order_purchase_timestamp > order_delivered_customer_date;
--result: 0 orders

--4.5: delivere estimate and purchase time
SELECT
    COUNT(order_id) AS orders_with_impossible_dates
FROM orders
WHERE order_purchase_timestamp >  order_estimated_delivery_date;
--result: 0 orders

--4.6: canceled orders with delivery dates
SELECT *
FROM orders
WHERE order_status = 'canceled' AND order_delivered_customer_date IS NOT NULL;
--Nothing can be analyse from the result, result looks normal except that 6 orders have deliveryy date with cancel order status.



--Check 5: orders per different payment types.
SELECT 
SUM(orders)
FROM(
SELECT 
    COUNT(DISTINCT(order_id)) AS orders
FROM order_payments
GROUP BY order_id
)t;
--result 99440, total ordes are 99441. One orders missing. It is the order with no payment, found in integrity check


SELECT
    COUNT(DISTINCT(order_id)) AS orders,
    payment_type
FROM order_payments
GROUP BY payment_type
ORDER BY COUNT(DISTINCT(order_id));
--Total of all orders across different payment types comes out to be 101686, which is more than 99440. It is because some orders have been paid through multiple payments,
--which has been confiremed in grain checks section, that orders which multiple payments exists.
/*
result
Orders  Payment_type
3	    not_defined
1528	debit_card
3866	voucher
19784	boleto
76505	credit_card

3 orders are from not defined category, and very few payments have been made through debit cards and vouchers.
*/
--checking is there anything odd in payment with not defined category

SELECT *
FROM order_payments
WHERE payment_type = 'not_defined';
--These three have payment_value equal to 0. Investigating those orders futher.

SELECT *
FROM orders
WHERE order_id IN ('4637ca194b6387e2d538dc89b124b0ee', '00b1cb0320190ca0daa2c88b35206009','c8c528189310eaa44a745b8d9d26908b') 
--All three of these orders canceled even before being approved. 

SELECT *
FROM order_items
WHERE order_id IN ('4637ca194b6387e2d538dc89b124b0ee', '00b1cb0320190ca0daa2c88b35206009','c8c528189310eaa44a745b8d9d26908b') 
--No record of these orders in items table, obviously because they were canceled even before being approved. 

--conclusion: I think these three orders where some kind of glitches, hence they're excluded from payment mix analysis because they were never paid.


-- SUMMARY 
-- Trend window: Feb 2017 to Aug 2018 (19 months); Jan 2017 = ramp-up, 2016 and Sep-Oct 2018 excluded
-- Delivered orders: 96478 (97.02%) -> base of delivery analysis, 8 of them have no customer
-- delivery date -> excluded from delay calculations.
-- Date anomalies: 1359 orders (approval after carrier handoff) and 23 (carrier handoff after customer
-- delivery) -> stage durations NULL + flagged, orders kept elsewhere.
-- Payments: 3 not_defined payments = canceled orders with value 0 -> excluded from payment mix analysis.
