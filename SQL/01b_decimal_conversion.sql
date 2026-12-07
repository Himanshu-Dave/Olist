SELECT SUM(price) AS price_sum, SUM(freight_value) AS freight_sum FROM order_items;
SELECT SUM(payment_value) AS payment_sum FROM order_payments;

--price_sum = 13591643.7017204
--freight_sum = 2251909.54300012
--payment_sum = 16008872.1200548

ALTER TABLE order_items ALTER COLUMN price decimal(10,2) NULL;
ALTER TABLE order_items ALTER COLUMN freight_value decimal(10,2) NULL;
ALTER TABLE order_payments ALTER COLUMN payment_value decimal(10,2) NULL;

SELECT SUM(price) AS price_sum, SUM(freight_value) AS freight_sum FROM order_items;
SELECT SUM(payment_value) AS payment_sum FROM order_payments;

--price_sum = 13591643.70
--freight_sum = 2251909.54
--payment_sum = 16008872.12