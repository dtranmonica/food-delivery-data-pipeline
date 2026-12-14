DROP TABLE IF EXISTS payments, order_items, orders, restaurants, users CASCADE;

CREATE TABLE users(
    user_id SERIAL PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    city VARCHAR(50) NOT NULL,
    street_address VARCHAR (150) NOT NULL,
    signup_date DATE NOT NULL,
    referral_code VARCHAR(20)
);

CREATE TABLE restaurants(
    restaurant_id SERIAL PRIMARY KEY,
    res_name VARCHAR(100) NOT NULL,
    res_city VARCHAR(50) NOT NULL,
    res_address VARCHAR(150) NOT NULL,
    cuisine_type VARCHAR(50) NOT NULL,
    commission_rate NUMERIC(4,2) NOT NULL 
        CHECK (commission_rate >= 0 AND commission_rate <= 1)
);

CREATE TABLE orders(
    order_id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(user_id),
    restaurant_id INTEGER NOT NULL REFERENCES restaurants(restaurant_id),
    order_time TIMESTAMP NOT NULL,
    delivery_time TIMESTAMP,
    status VARCHAR(20) NOT NULL DEFAULT 'Pending'
        CHECK (status IN ('Pending', 'Completed', 'Cancelled', 'Refunded')),
    subtotal NUMERIC(10,2) NOT NULL,
    discount_amount NUMERIC(10,2)
);

CREATE TABLE order_items(
    item_id SERIAL PRIMARY KEY,
    order_id INTEGER NOT NULL REFERENCES orders(order_id),
    dish_name VARCHAR(50) NOT NULL,
    quantity INTEGER NOT NULL
        CHECK (quantity > 0),
    unit_price NUMERIC(10,2) NOT NULL
        CHECK (unit_price >= 0)
);

CREATE TABLE payments(
    payment_id SERIAL PRIMARY KEY,
    order_id INTEGER NOT NULL REFERENCES orders(order_id),
    payment_status VARCHAR(50) NOT NULL
        CHECK (payment_status IN ('Successful', 'Unsuccessful')),
    payment_method VARCHAR(30) NOT NULL,
    paid_at TIMESTAMP
);


    