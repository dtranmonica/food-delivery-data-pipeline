import sys
from pathlib import Path
import random
from datetime import datetime, timedelta
from faker import Faker

sys.path.append(str(Path(__file__).resolve().parent.parent))
from scripts.db_connector import get_raw_connection, logger

fake = Faker()
Faker.seed(42)
random.seed(42)

CITIES = ["Sydney", "Melbourne", "Brisbane", "Perth", "Adelaide"]

MENU_BY_CUISINE = {
    "Vietnamese": [
        ("Pho Bo", 18.50), ("Banh Mi Thit", 11.00), ("Bun Cha", 19.00),
        ("Fresh Spring Rolls", 9.50), ("Vietnamese Iced Coffee", 6.50)
    ],
    "Japanese": [
        ("Salmon Sashimi", 22.00), ("Chicken Katsu Curry", 19.50), ("Tonkotsu Ramen", 20.00),
        ("Gyoza (6 pcs)", 10.50), ("Matcha Latte", 6.00)
    ],
    "Italian": [
        ("Margherita Pizza", 21.00), ("Spaghetti Carbonara", 23.00), ("Tiramisu", 12.00),
        ("Garlic Bread", 8.00), ("Lasagna", 24.50)
    ],
    "Burgers": [
        ("Classic Cheeseburger", 16.50), ("Double Bacon Burger", 21.00),
        ("Loaded Fries", 10.00), ("Chocolate Milkshake", 8.50), ("Onion Rings", 9.00)
    ],
    "Thai": [
        ("Pad Thai", 18.50), ("Green Curry Chicken", 19.50), ("Tom Yum Soup", 16.00),
        ("Mango Sticky Rice", 11.50), ("Thai Milk Tea", 6.50)
    ]
}

def seed_database():
    conn = get_raw_connection()
    cur = conn.cursor()

    try:
        logger.info("1. Cleaning existing data...")
        cur.execute("TRUNCATE TABLE payments, order_items, orders, restaurants, users RESTART IDENTITY CASCADE")

        logger.info("2. Inserting users...")
        users_data = []
        base_date = datetime(2026, 11, 30)
        for _ in range(200):
            full_name = fake.name()
            city = random.choice(CITIES)
            street_address = fake.street_address()
            signup_date = (base_date - timedelta(days=random.randint(10, 365))).date()
            referral_code = f"REF{random.randint(100, 999)}" if random.random() < 0.3 else None
            users_data.append((full_name, city, street_address, signup_date, referral_code))

        cur.executemany(
            """
            INSERT INTO users (full_name, city, street_address, signup_date, referral_code)
            VALUES (%s, %s, %s, %s, %s);
            """,
            users_data
        )

        logger.info("3. Inserting restaurants...")
        restaurants_data = []
        cuisines = list(MENU_BY_CUISINE.keys())
        for i in range(30):
            cuisine = cuisines[i % len(cuisines)]
            res_name = f"{fake.last_name()}'s {cuisine} Kitchen"
            res_city = random.choice(CITIES)
            res_address = fake.street_address()
            commission_rate = round(random.uniform(0.15, 0.30), 2)
            restaurants_data.append((res_name, res_city, res_address, cuisine, commission_rate))

        cur.executemany(
            """
            INSERT INTO restaurants (res_name, res_city, res_address, cuisine_type, commission_rate)
            VALUES (%s, %s, %s, %s, %s);
            """,
            restaurants_data
        )

        cur.execute("SELECT restaurant_id, cuisine_type FROM restaurants;")
        rest_cuisine_map = dict(cur.fetchall())

        logger.info("4. Inserting orders, order_items, and payments...")
        active_user_ids = list(range(1, 176))
        payment_methods = ["Credit Card", "Apple Pay", "Google Pay", "PayPal", "Cash"]

        for order_idx in range(1, 1201):
            user_id = random.choice(active_user_ids)
            restaurant_id = random.randint(1, 30)
            cuisine = rest_cuisine_map[restaurant_id]

            if user_id >= 150:
                days_ago = random.randint(65, 300)
            else:
                days_ago = random.randint(0, 180)

            order_time = base_date - timedelta(
                days=days_ago,
                hours=random.randint(0, 23),
                minutes=random.randint(0, 59)
            )

            if days_ago == 0 and random.random() < 0.2:
                status = "Pending"
            else:
                status = random.choices(
                    ["Completed", "Cancelled", "Refunded"],
                    weights=[0.82, 0.12, 0.06],
                    k=1
                )[0]

            if status in ("Cancelled", "Pending"):
                delivery_time = None
            else:
                trap_roll = random.random()
                if trap_roll < 0.03:
                    delivery_time = None
                elif trap_roll < 0.05:
                    delivery_time = order_time - timedelta(minutes=random.randint(5, 20))
                else:
                    delivery_time = order_time + timedelta(minutes=random.randint(20, 65))

            menu = MENU_BY_CUISINE[cuisine]
            chosen_dishes = random.sample(menu, k=random.randint(1, 4))
            items_to_insert = []
            subtotal = 0.0

            for dish_name, unit_price in chosen_dishes:
                qty = random.choices([1, 2, 3], weights=[0.7, 0.2, 0.1], k=1)[0]
                subtotal += unit_price * qty
                items_to_insert.append((order_idx, dish_name, qty, unit_price))

            subtotal = round(subtotal, 2)

            if random.random() < 0.40:
                discount_amount = None
            else:
                discount_amount = round(random.choice([0.0, 3.0, 5.0, 8.0]), 2)
                if discount_amount > subtotal:
                    discount_amount = 0.0

            cur.execute(
                """
                INSERT INTO orders (user_id, restaurant_id, order_time, delivery_time, status, subtotal, discount_amount)
                VALUES (%s, %s, %s, %s, %s, %s, %s);
                """,
                (user_id, restaurant_id, order_time, delivery_time, status, subtotal, discount_amount)
            )

            cur.executemany(
                "INSERT INTO order_items (order_id, dish_name, quantity, unit_price) VALUES (%s, %s, %s, %s);",
                items_to_insert
            )

            method = random.choice(payment_methods)
            if status == "Cancelled":
                cur.execute(
                    "INSERT INTO payments (order_id, payment_status, payment_method, paid_at) VALUES (%s, %s, %s, %s);",
                    (order_idx, "Unsuccessful", method, None)
                )
            elif status == "Pending":
                pay_stat = random.choice(["Successful", "Unsuccessful"])
                paid_at = order_time + timedelta(minutes=1) if pay_stat == "Successful" else None
                cur.execute(
                    "INSERT INTO payments (order_id, payment_status, payment_method, paid_at) VALUES (%s, %s, %s, %s);",
                    (order_idx, pay_stat, method, paid_at)
                )
            else:
                if random.random() < 0.10:
                    cur.execute(
                        "INSERT INTO payments (order_id, payment_status, payment_method, paid_at) VALUES (%s, %s, %s, %s);",
                        (order_idx, "Unsuccessful", method, None)
                    )
                paid_at = order_time + timedelta(minutes=random.randint(1, 3))
                cur.execute(
                    "INSERT INTO payments (order_id, payment_status, payment_method, paid_at) VALUES (%s, %s, %s, %s);",
                    (order_idx, "Successful", method, paid_at)
                )

        conn.commit()
        logger.info("Database seeded successfully!")
    except Exception as e:
        conn.rollback()
        logger.error(f"Error seeding database: {e}")
        raise
    finally:
        cur.close()
        conn.close()
        logger.info("Done! All sample data seeded successfully.")

if __name__ == "__main__":
    seed_database()