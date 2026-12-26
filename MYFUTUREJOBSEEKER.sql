CREATE DATABASE IF NOT EXISTS Ecommerce_RFM;
USE Ecommerce_RFM;

CREATE TABLE products (
    product_id INT PRIMARY KEY,
    product_name VARCHAR(100) NOT NULL,
    category VARCHAR(50) NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL
);

CREATE TABLE customers (
    customer_id INT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    age INT CHECK (age >= 18),
    city VARCHAR(50) NOT NULL,
    join_date DATE NOT NULL,
    loyalty_tier VARCHAR(20) DEFAULT 'Standard',
    loyalty_points INT DEFAULT 0
);

CREATE TABLE orders (
    order_id INT PRIMARY KEY,
    customer_id INT NOT NULL,
    product_id INT NOT NULL,
    order_date DATE NOT NULL,
    quantity INT CHECK (quantity > 0),
    total_amount DECIMAL(10,2) NOT NULL,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- Indexes for fast analytical & Power BI queries
CREATE INDEX idx_order_date ON orders(order_date);
CREATE INDEX idx_cust_city ON customers(city);

USE ecommerce_rfm;
SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE orders;
TRUNCATE TABLE customers;
TRUNCATE TABLE products;
SET FOREIGN_KEY_CHECKS = 1;


USE ecommerce_rfm;

-- 1. Stored Procedure to automate VIP / Gold / Standard tiers
DELIMITER //
CREATE PROCEDURE UpdateCustomerLoyalty()
BEGIN
    UPDATE customers c
    LEFT JOIN (
        SELECT customer_id, COALESCE(SUM(total_amount), 0) AS total_spent
        FROM orders
        GROUP BY customer_id
    ) o ON c.customer_id = o.customer_id
    SET 
        c.loyalty_points = FLOOR(COALESCE(o.total_spent, 0) / 100),
        c.loyalty_tier = CASE 
            WHEN COALESCE(o.total_spent, 0) >= 35000 THEN 'VIP'
            WHEN COALESCE(o.total_spent, 0) >= 15000 THEN 'Gold'
            ELSE 'Standard'
        END;
END //
DELIMITER ;

-- Execute the procedure
CALL UpdateCustomerLoyalty();

-- 2. View 1: Executive Dashboard Summary
CREATE OR REPLACE VIEW DashboardSummary AS
SELECT 
    c.city,
    c.loyalty_tier,
    DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
    COUNT(DISTINCT c.customer_id) AS active_customers,
    COUNT(o.order_id) AS total_orders,
    ROUND(SUM(o.total_amount), 2) AS total_revenue,
    ROUND(AVG(o.total_amount), 2) AS avg_order_value
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
GROUP BY c.city, c.loyalty_tier, DATE_FORMAT(o.order_date, '%Y-%m');

-- 3. View 2: Top 5 Spenders in Every City using DENSE_RANK()
CREATE OR REPLACE VIEW TopCitySpenders AS
WITH CitySpend AS (
    SELECT 
        c.customer_id,
        c.name,
        c.city,
        c.loyalty_tier,
        SUM(o.total_amount) AS lifetime_spend,
        DENSE_RANK() OVER (PARTITION BY c.city ORDER BY SUM(o.total_amount) DESC) AS city_rank
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_id, c.name, c.city, c.loyalty_tier
)
SELECT * FROM CitySpend WHERE city_rank <= 5;

-- Verify your ranked top spenders!
SELECT * FROM TopCitySpenders;

USE ecommerce_rfm;
SET SQL_SAFE_UPDATES = 0;
CALL UpdateCustomerLoyalty();
SET SQL_SAFE_UPDATES = 1;

-- Verify that VIP and Gold tiers are now updated!
SELECT loyalty_tier, COUNT(*) AS customer_count FROM customers GROUP BY loyalty_tier;


