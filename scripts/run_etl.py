import sys
from pathlib import Path
from datetime import datetime

#Ensure project root is in sys.path so imports work from any working directory
sys.path.append(str(Path(__file__).resolve().parent.parent))
from scripts.db_connector import get_raw_connection, logger

def get_watermark(cur, pipeline_name: str) -> datetime:
    """ Retrieve the last loaded timestamp watermark for a given dw table."""
    cur.execute(
        "SELECT last_loaded_timestamp FROM dw.etl_metadata WHERE pipeline_name = %s;",
        (pipeline_name,)
    )
    row = cur.fetchone()
    return row[0] if row else datetime(1970, 1, 1)

def update_watermark(cur, pipeline_name: str, new_watermark: datetime):
    """ Update the watermark timestamp after a successful incremental load."""
    cur.execute(
        """ UPDATE dw.etl_metadata
            SET last_loaded_timestamp = %s,
                updated_at = CURRENT_TIMESTAMP
            WHERE pipeline_name = %s;
        """,
        (new_watermark, pipeline_name)
    )

def load_dim_users(cur):
    """ Incrementally extract and upsert changed/new users into dw.dim_users."""
    last_ts = get_watermark(cur, "dim_users")

    # Find the upper bound timestamp of new/modified records in this batch
    cur.execute(
        "SELECT MAX(updated_at) FROM users WHERE updated_at > %s;", (last_ts,))
    max_ts = cur.fetchone()[0]

    if max_ts is None:
        logger.info(f"dim_users: No new or updated records since {last_ts}.")
        return

    cur.execute(
        """
        INSERT INTO dw.dim_users (user_id, full_name, city, signup_date, signup_cohort_month)
        SELECT
            user_id,
            full_name,
            city,
            signup_date,
            DATE_TRUNC('month', signup_date)::DATE AS signup_cohort_month
        FROM users
        WHERE updated_at > %s AND updated_at <= %s
        ON CONFLICT (user_id) DO UPDATE SET
            full_name = EXCLUDED.full_name,
            city = EXCLUDED.city;
        """,
        (last_ts, max_ts)
    )
    affected_rows = cur.rowcount
    update_watermark(cur, "dim_users", max_ts)
    logger.info(f"dim_users: Upserted {affected_rows} records (Watermark: {last_ts} -> {max_ts}.")

def load_dim_restaurants(cur):
    """ Incrementally extract and upsert changed/new restaurants into dw.dim_restaurants."""
    last_ts = get_watermark(cur, "dim_restaurants")

    cur.execute("SELECT MAX(updated_at) FROM restaurants WHERE updated_at > %s;", (last_ts,))
    max_ts = cur.fetchone()[0]

    if max_ts is None:
        logger.info(f"dim_restaurants: No new or updated records since {last_ts}.")
        return

    cur.execute(
        """
        INSERT INTO dw.dim_restaurants (restaurant_id, res_name, res_city, cuisine_type, commission_rate)
        SELECT
            restaurant_id,
            res_name,
            res_city,
            cuisine_type,
            commission_rate
        FROM restaurants
        WHERE updated_at > %s AND updated_at <= %s
        ON CONFLICT (restaurant_id) DO UPDATE SET
            res_name = EXCLUDED.res_name,
            res_city = EXCLUDED.res_city,
            cuisine_type = EXCLUDED.cuisine_type,
            commission_rate = EXCLUDED.commission_rate;
        """,
        (last_ts, max_ts)
    )
    affected_rows = cur.rowcount
    update_watermark(cur, "dim_restaurants", max_ts)
    logger.info(f"dim_restaurants: Upserted {affected_rows} records (Watermark: {last_ts} -> {max_ts}).")


def load_fact_orders(cur):
    """ Incrementally extract and upsert completed orders into dw.fact_orders."""
    last_ts = get_watermark(cur, "fact_orders")

    cur.execute("SELECT MAX(updated_at) FROM orders WHERE updated_at > %s;", (last_ts,))
    max_ts = cur.fetchone()[0]

    if max_ts is None:
        logger.info(f"fact_orders: No new or updated records since {last_ts}.")
        return

    cur.execute(
        """
        WITH successful_payments AS (
            SELECT DISTINCT order_id, payment_method
            FROM payments
            WHERE payment_status = 'Successful'
        )
        INSERT INTO dw.fact_orders(
            order_id, user_id, restaurant_id, order_date, status,
            commission_rate, payment_method, subtotal, discount_amount,
            net_revenue, platform_commission, delivery_minutes
        )
        SELECT
            o.order_id,
            o.user_id,
            o.restaurant_id,
            DATE(o.order_time) AS order_date,
            o.status,
            r.commission_rate,
            sp.payment_method,
            o.subtotal,
            COALESCE(o.discount_amount, 0) AS discount_amount,
            o.subtotal - COALESCE(o.discount_amount, 0) AS net_revenue,
            ROUND((o.subtotal - COALESCE(o.discount_amount, 0)) * r.commission_rate, 2) AS platform_commission,
            ROUND(EXTRACT(EPOCH FROM (o.delivery_time - o.order_time)) / 60.0, 1) AS delivery_minutes
        FROM orders o
        JOIN restaurants r ON o.restaurant_id = r.restaurant_id
        JOIN successful_payments sp ON o.order_id = sp.order_id
        WHERE o.status = 'Completed'
          AND o.updated_at > %s
          AND o.updated_at <= %s
        ON CONFLICT (order_id) DO UPDATE SET
            status = EXCLUDED.status,
            payment_method = EXCLUDED.payment_method,
            subtotal = EXCLUDED.subtotal,
            discount_amount = EXCLUDED.discount_amount,
            net_revenue = EXCLUDED.net_revenue,
            platform_commission = EXCLUDED.platform_commission,
            delivery_minutes = EXCLUDED.delivery_minutes;
        """,
        (last_ts, max_ts)
    )
    affected_rows = cur.rowcount
    update_watermark(cur, "fact_orders", max_ts)
    logger.info(f"fact_orders: Upserted {affected_rows} records (Watermark: {last_ts} -> {max_ts}).")

def run_incremental_etl():
    """ Execute the full incremental ETL pipeline from OTLP to Data Warehouse."""
    conn = get_raw_connection()
    cur = conn.cursor()

    try:
        logger.info("Starting timestamp-based incremental ETL pipeline...")
        #Load dimensions first to satisfy foreign key constraints on fact_orders
        load_dim_users(cur)
        load_dim_restaurants(cur)
        load_fact_orders(cur)

        conn.commit()
        logger.info("Incremental ETL pipeline completed successfully!")
    except Exception as e:
        conn.rollback()
        logger.error(f"Incremental ETL pipeline failed: {e}")
        raise
    finally:
        cur.close()
        conn.close()

if __name__ == "__main__":
    run_incremental_etl()