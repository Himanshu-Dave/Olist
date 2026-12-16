-- Q1: Trend and seasonality. How do monthly orders and revenue change over time, 
-- and do 2017 and 2018 show the same seasonal peaks and troughs? 
-- Views used: vw_order_revenue, vw_order_clean
-- Definitions: Taking only the rows whose order_status is delievered and which have items. Months would be from
-- feb 2017 to august 2018 (reason discussed in data checks). The negativve sign in revenue/order change by month pct
-- shows the decerease in orders/revenue compared to last month, in percentage. The relative change column is only for 
-- feb to august (months which are useful for trend analysis and occur in both years), formula used is
-- ((revenue or order of 2018 months / revenue or order for 2017 months) - 1) *100. It is null for 2017 months because no 
-- previous year month to compare relative change to.
-- Scope: 95453 orders in the window . The same window holds 98292 orders
--  of all statuses, so 2839 (2.9%) are left out: non-delivered orders, orders
--  without items, and delivered orders without a delivery date.

SELECT
	YEAR(voc.order_purchase_timestamp) AS year,
	MONTH(voc.order_purchase_timestamp) AS months,
	COUNT(voc.order_id) AS orders,
	SUM(vor.order_total_value) AS revenue_monthly,

	( ( SUM(vor.order_total_value) - LAG(SUM(vor.order_total_value)) OVER(ORDER BY YEAR(voc.order_purchase_timestamp) ,MONTH(voc.order_purchase_timestamp)) ) )
			/ LAG(SUM(vor.order_total_value)) OVER(ORDER BY YEAR(voc.order_purchase_timestamp) ,MONTH(voc.order_purchase_timestamp))*100 AS revenue_change_by_month_pct,

	( ( COUNT(voc.order_id) - LAG(COUNT(voc.order_id)) OVER(ORDER BY YEAR(voc.order_purchase_timestamp) ,MONTH(voc.order_purchase_timestamp))*1.0 ) )
			/ LAG(COUNT(voc.order_id)) OVER(ORDER BY YEAR(voc.order_purchase_timestamp) ,MONTH(voc.order_purchase_timestamp))*1.0 *100 AS orders_change_by_month_pct,

	RANK() OVER(ORDER BY SUM(vor.order_total_value) DESC) AS rank_acc_to_revenue,
	RANK() OVER(ORDER BY COUNT(voc.order_id) DESC) AS rank_acc_to_orders,

	((COUNT(voc.order_id) * 1.0 / LAG(COUNT(voc.order_id), 12) OVER(ORDER BY YEAR(voc.order_purchase_timestamp), MONTH(voc.order_purchase_timestamp))) - 1) * 100 
		AS relative_orders_change_2018_wrt_2017_feb_to_aug,
	((SUM(vor.order_total_value) * 1.0 / LAG(SUM(vor.order_total_value), 12) OVER(ORDER BY YEAR(voc.order_purchase_timestamp), MONTH(voc.order_purchase_timestamp))) - 1) * 100 
		AS relative_revenue_change_2018_wrt_2017_feb_to_aug

FROM vw_order_revenue vor
JOIN vw_order_clean voc
	ON voc.order_id = vor.order_id
WHERE (YEAR(voc.order_purchase_timestamp) != 2016) AND NOT
	(YEAR(voc.order_purchase_timestamp) = 2017 AND MONTH(voc.order_purchase_timestamp) = 1) AND NOT 
	(YEAR(voc.order_purchase_timestamp) = 2018 AND MONTH(voc.order_purchase_timestamp) IN (9,10))
GROUP BY YEAR(voc.order_purchase_timestamp), MONTH(voc.order_purchase_timestamp)
ORDER BY YEAR(voc.order_purchase_timestamp), MONTH(voc.order_purchase_timestamp)


-- result: Orders go from 1,653 (Feb 2017) to 4,193 (Aug 2017), peak at 7,288 in Nov 2017,
--   and are 6,351 in Aug 2018. Revenue goes from 271,239 to 645,832, peaks at 1,153,229
--   (Nov 2017), and is 985,492 in Aug 2018. Nov 2017 ranks 1st on both measures, Feb 2017 last.
--   Nov 2017 is +62.8% orders and +53.5% revenue vs Oct, then -24.4% / -26.9% in Dec.
--   Feb to Aug within 2017: orders +153.7%, revenue +138.1%.
--   Feb to Aug within 2018: orders -3.1%, revenue +2.0%. Jan-Aug 2018 orders stay between 6,096 and 7,069.
--   YoY Feb-Aug 2018 vs 2017, orders: +296.6, +175.1, +195.2, +90.4, +94.4, +59.0, +51.5 (%).
--   YoY revenue: +256.2, +170.5, +189.9, +99.2, +106.4, +81.4, +52.6 (%).
--   7-month totals: orders 21,247 -> 45,708 (+115.13%), revenue 3,345,221 -> 7,372,647 (+120.4%).
-- finding: Orders and revenue grew fast through 2017, peaked in Nov 2017, and then stayed on a
--   plateau through 2018 (Feb to Aug orders -3%, revenue +2%). YoY growth therefore shrinks from
--   about +297% orders in Feb to about +52% in Aug, because 2017's base was rising while
--   2018 was flat. The pattern is growth followed by a plateau, and seasonality can't be separated from it.
-- caveat: 19 months with one Nov peak and no Nov 2018, so there is no way to tell whether the peak repeats.
--   Its cause was not investigated. Revenue rose less than orders in Nov (+53.5% vs +62.8%),
--   which implies a lower average order value that month; AOV was not computed here.
--   The only month that fell in both years is June (orders -11.6% in 2017, -9.7% in 2018 vs May):
--   two observations, a hint at most. Early-month YoY percentages are large mainly because
--   2017's base was small. Delivered orders only.