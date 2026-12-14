import sys
import random
from pathlib import Path
from datetime import datetime, timedelta
from faker import Faker

# Ensure project root is in sys.path
sys.path.append(str(Path(__file__).resolve().parent.parent))
from scripts.db_connector import get_raw_connection,logger
from scripts.seed_data import CITIES, MENU_BY_CUISINE

fake = Faker()

def generate_next_day_data(num_new_users: int = 5, num_new_orders: int = 25):
    """Simulate and insert one incremental day of users, orders, items, and payments."""
    conn = get_raw_connection()
    cur = conn.cursor()

    try:
        # 1. Find the latest order date in the database to determine the next simulation day
        cur.execute("SELECT MAX(order_time) FROM orders;")
        max_order_time = cur.fetchone()[0]

        if max_order_time is None:
            logger.warning("Orders table is empty. Please run seed_data.py first.")
            return

        target_date = (max_order_time + timedelta(days=1)).date()
        logger.info(f"Generating incremental data for date: {target_date}")

        # 2. Insert new users signed up on target_date
        users_data = []
        for _ in range(num_new_users):
            full_name = fake.name()
            city = random.choice(CITIES)
            street_address = fake.street_address()
            referral_code = f"REF{random.randint(100, 999)}" if random.random() < 0.3 else None
            users_data.append((full_name, city, street_address, target_date, referral_code))

        cur.executemany(
            """INSERT INTO users (full_name, city, street_address, signup_date, referral_code)
                VALUES (%s, %s, %s, %s, %s);
            """,
            users_data
        )
        logger.info(f"Inserted {num_new_users} new users for {target_date}.")

        # 3. Fetch valid user_ids and restaurant_ids currently in the DB
        cur.execute("SELECT user_id FROM users;")
        all_user_ids = [row[0] for row in cur.fetchall()]

        cur.execute("SELECT restaurant_id, cuisine_type FROM restaurants;")
        rest_cuisine_map = dict(cur.fetchall())
        all_restaurant_ids = list(rest_cuisine_map.keys())

        payment_methods = ["Credit Card", "Apple Pay", "Google Pay", "PayPal", "Cash"]

        # 4. Generate new orders throughout target_date
        for _ in range(num_new_orders):
            user_id = random.choice(all_user_ids)
            restaurant_id = random.choice(all_restaurant_ids)
            cuisine = rest_cuisine_map[restaurant_id]

            order_time = datetime.combine(target_date, datetime.min.time()) + timedelta(
                hours=random.randint(8, 22),
                minutes=random.randint(0, 59),
                seconds=random.randint(0, 59)
            )

            status = random.choices(
                ["Completed", "Cancelled", "Refunded"],
                weights=[0.85, 0.10, 0.05],
                k=1
            )[0]

            if status == "Cancelled":
                delivery_time = None
            else:
                #Add data anomalies (null or invalid delivery_time)
                trap_roll = random.random()
                if trap_roll < 0.02:
                    delivery_time = None
                elif trap_roll < 0.04:
                    delivery_time = order_time - timedelta(minutes=random.randint(5,15))
                else:
                    delivery_time = order_time + timedelta(minutes=random.randint(20, 60))

            menu = MENU_BY_CUISINE[cuisine]
            chosen_dishes = random.sample(menu, k=random.randint(1, 4))
            subtotal = round(sum(price * random.randint(1, 2) for _, price in chosen_dishes), 2)

            discount_amount = round(random.choice([0.0, 3.0, 5.0]), 2)
            if discount_amount > subtotal:
                discount_amount = 0.0

            # Insert order and retrieve the auto-generated order_id using RETURNING
            cur.execute(
                """
                INSERT INTO orders (user_id, restaurant_id, order_time, delivery_time, status, subtotal, discount_amount)
                VALUES (%s, %s, %s, %s, %s, %s, %s)
                RETURNING order_id;
                """,
                (user_id, restaurant_id, order_time, delivery_time, status, subtotal, discount_amount)
            )
            new_order_id = cur.fetchone()[0]

            #Insert order items
            items_to_insert = [
                (new_order_id, dish_name, random.randint(1, 2), unit_price)
                for dish_name, unit_price in chosen_dishes
            ]
            cur.executemany(
                "INSERT INTO order_items (order_id, dish_name, quantity, unit_price) VALUES (%s, %s, %s, %s);",
                items_to_insert
            )

            # Insert payment record
            method = random.choice(payment_methods)
            if status == "Cancelled":
                cur.execute(
                    "INSERT INTO payments (order_id, payment_status, payment_method, paid_at) VALUES (%s, %s, %s, %s);",
                    (new_order_id, "Unsuccessful", method, None)
                )
            else:
                paid_at = order_time + timedelta(minutes=random.randint(1, 3))
                cur.execute(
                    "INSERT INTO payments (order_id, payment_status, payment_method, paid_at) VALUES (%s, %s, %s, %s);",
                    (new_order_id, "Successful", method, paid_at)
                )
        conn.commit()
        logger.info(f"Successfully generated {num_new_orders} incremental orders for {target_date}!")

    except Exception as e:
        conn.rollback()
        logger.error(f"Failed to generate incremental data: {e}")
        raise
    finally:
        cur.close()
        conn.close()

if __name__ == "__main__":
    generate_next_day_data()