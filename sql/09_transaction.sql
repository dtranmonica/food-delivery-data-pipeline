-- 21A. Transaction Integrity & Automation (ACID Transaction)

BEGIN;    
    INSERT INTO orders (order_id, user_id, restaurant_id, status, order_time, subtotal, discount_amount)
    VALUES (9999, 1, 1, 'Pending', NOW(), 35.00, 0);

    INSERT INTO order_items(order_id, dish_name, quantity, unit_price)
    VALUES (9999, 'Bo La Lot', 2, 35.00);

    INSERT INTO payments (payment_id, payment_method, payment_status, paid_at)
    VALUES (9999, 'Card', 'InvalidStatus', 35.00, NOW());

COMMIT;

DELETE FROM payments
WHERE order_id = 9999;

DELETE FROM order_items
WHERE order_id = 9999;

DELETE FROM orders
WHERE order_id = 9999;

SELECT *
FROM orders
WHERE order_id = 9999;


-- 21B. Stored Procedure, ETL automation

CREATE OR REPLACE PROCEDURE sp_refresh_dw_and_marts()
LANGUAGE plpgsql
AS $$
BEGIN
    REFRESH MATERIALIZED VIEW mv_daily_city_performance;
    RAISE NOTICE 'Data Marts refreshed successfully at %', NOW();
END;
$$;

CALL sp_refresh_dw_and_marts();

