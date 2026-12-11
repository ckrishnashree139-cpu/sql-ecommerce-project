-- =========================================================
-- E-Commerce Sales Analytics : Schema
-- Engine: SQLite 3.25+ (standard SQL, window functions)
-- =========================================================
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS customers;

CREATE TABLE customers (
    customer_id   INTEGER PRIMARY KEY,
    customer_name TEXT    NOT NULL,
    city          TEXT    NOT NULL,
    signup_date   DATE    NOT NULL
);

CREATE TABLE products (
    product_id   INTEGER PRIMARY KEY,
    product_name TEXT    NOT NULL,
    category     TEXT    NOT NULL,
    unit_price   REAL    NOT NULL CHECK (unit_price > 0)
);

CREATE TABLE orders (
    order_id     INTEGER PRIMARY KEY,
    customer_id  INTEGER NOT NULL REFERENCES customers(customer_id),
    order_date   DATE    NOT NULL,
    status       TEXT    NOT NULL CHECK (status IN ('Delivered','Returned','Cancelled'))
);

CREATE TABLE order_items (
    order_item_id INTEGER PRIMARY KEY,
    order_id      INTEGER NOT NULL REFERENCES orders(order_id),
    product_id    INTEGER NOT NULL REFERENCES products(product_id),
    quantity      INTEGER NOT NULL CHECK (quantity > 0),
    unit_price    REAL    NOT NULL,
    discount_pct  REAL    NOT NULL DEFAULT 0 CHECK (discount_pct BETWEEN 0 AND 0.5)
);

CREATE INDEX idx_orders_customer ON orders(customer_id);
CREATE INDEX idx_orders_date     ON orders(order_date);
CREATE INDEX idx_items_order     ON order_items(order_id);
CREATE INDEX idx_items_product   ON order_items(product_id);

-- Reusable view: one row per sold line with net revenue (delivered orders only)
DROP VIEW IF EXISTS v_sales;
CREATE VIEW v_sales AS
SELECT  o.order_id,
        o.customer_id,
        o.order_date,
        strftime('%Y-%m', o.order_date)                         AS order_month,
        p.product_id,
        p.product_name,
        p.category,
        oi.quantity,
        ROUND(oi.quantity * oi.unit_price * (1 - oi.discount_pct), 2) AS net_revenue
FROM    orders o
JOIN    order_items oi ON oi.order_id  = o.order_id
JOIN    products    p  ON p.product_id = oi.product_id
WHERE   o.status = 'Delivered';
