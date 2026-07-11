-- Create Data base
CREATE DATABASE IF NOT EXISTS store_project;
USE store_project;

-- Create Tables

CREATE TABLE IF NOT EXISTS customers (
    customerid INT AUTO_INCREMENT PRIMARY KEY,
    country VARCHAR(50) NOT NULL
    );
   
   CREATE TABLE IF NOT EXISTS products (
	stockcode VARCHAR(20) PRIMARY KEY,
    description VARCHAR(100) NOT NULL,
    price FLOAT
    );
    
CREATE TABLE IF NOT EXISTS calendar (
    date DATE PRIMARY KEY,
    dayname VARCHAR(15),
    daytype VARCHAR(20)
);

CREATE TABLE holidays (
    date DATE,
    country VARCHAR(50),
    holiday_name VARCHAR(100),
    PRIMARY KEY (date, country, holiday_name)
);

CREATE TABLE IF NOT EXISTS  sales (
    saleid INT AUTO_INCREMENT PRIMARY KEY,
    invoicedate DATE NOT NULL,
    quantity INT NOT NULL,
    stockcode VARCHAR(20),
    customerid INT NOT NULL,

    FOREIGN KEY (stockcode) REFERENCES products(stockcode),
    FOREIGN KEY (customerid) REFERENCES customers(customerid)
);
-- Merge data with tables

-- We founf an error with the country in the repeated customer ID there where 8 so we diceded to ingore the fact.

INSERT INTO customers (customerid, country)
SELECT
    customerid,
    MAX(country)
FROM online_sales
WHERE customerid IS NOT NULL
  AND customerid <> 0
GROUP BY customerid;
  
SELECT *
FROM customers
LIMIT 10;

-- Create product 

INSERT INTO products (stockcode, description, price)
SELECT
    stockcode,
    MAX(description) AS description,
    MAX(price) AS price
FROM online_sales
WHERE stockcode IS NOT NULL
GROUP BY stockcode;

SELECT *
FROM products
LIMIT 10;
-- Calendar info
INSERT INTO calendar (date, dayname, daytype)
SELECT
    DATE(invoicedate) AS date,
    MAX(dayname) AS dayname,
    MAX(daytype) AS daytype
FROM online_sales
WHERE invoicedate IS NOT NULL
GROUP BY DATE(invoicedate);

-- Holiday info by country

INSERT INTO holidays (date, country, holiday_name)
SELECT DISTINCT
    DATE(invoicedate),
    country,
    name
FROM online_sales
WHERE name IS NOT NULL
  AND name <> '';
  
 -- Sales info
  
  ALTER TABLE sales
ADD COLUMN invoice VARCHAR(20);

INSERT INTO sales (invoice, invoicedate, quantity, stockcode, customerid)
SELECT
    invoice,
    DATE(invoicedate),
    quantity,
    stockcode,
    customerid
FROM online_sales
WHERE customerid IS NOT NULL
  AND customerid <> 0
  AND stockcode IS NOT NULL;
  
-- Founded that sales is not related to calendar and calendar to holidays work on the relation

ALTER TABLE sales
ADD CONSTRAINT fk_sales_calendar
FOREIGN KEY (invoicedate)
REFERENCES calendar(date);  

ALTER TABLE holidays
ADD CONSTRAINT fk_holidays_calendar
FOREIGN KEY (date)
REFERENCES calendar(date);

-- 1 TOP TEN CLIENTS
SELECT
    c.customerid,
    c.country,
    SUM(s.quantity * p.price) AS total_revenue
FROM sales s
JOIN customers c
    ON s.customerid = c.customerid
JOIN products p
    ON s.stockcode = p.stockcode
GROUP BY
    c.customerid,
    c.country
ORDER BY total_revenue DESC
LIMIT 10;

-- 2 TOP TEN COUNTRIES
SELECT
	c.country,
		SUM(s.quantity * p.price) AS total_revenue,
        SUM(s.quantity) AS total_units
	FROM sales s
    JOIN customers c
		ON s.customerid = c.customerid
    JOIN products p
		ON s.stockcode = p.stockcode
	GROUP BY
	c.country
ORDER BY total_revenue DESC
LIMIT 10;

-- 3 Holiday and weekend analisys per avg day

SELECT
    day_category,
    COUNT(*) AS number_of_days,
    AVG(daily_units) AS avg_units_per_day,
    AVG(daily_revenue) AS avg_revenue_per_day
FROM (
    SELECT
        s.invoicedate,

        CASE
            WHEN h.holiday_name IS NOT NULL THEN 'Holiday'
            WHEN cal.daytype = 'Weekend' THEN 'Weekend'
            ELSE 'Weekday'
        END AS day_category,

        SUM(s.quantity) AS daily_units,
        SUM(s.quantity * p.price) AS daily_revenue

    FROM sales s

    JOIN calendar cal
        ON s.invoicedate = cal.date

    JOIN customers c
        ON s.customerid = c.customerid

    JOIN products p
        ON s.stockcode = p.stockcode

    LEFT JOIN holidays h
        ON h.date = s.invoicedate
       AND h.country = c.country

    GROUP BY
        s.invoicedate,
        day_category
) AS daily_sales

GROUP BY day_category
ORDER BY avg_revenue_per_day DESC;
-- Globaly there is no big impact on holidays so lets check to countrys to take a closer look
-- Count number of days and holidays in GB and DE
SELECT
    c.country,

    CASE
        WHEN h.holiday_name IS NOT NULL THEN 'Holiday'
        WHEN cal.daytype = 'Weekend' THEN 'Weekend'
        ELSE 'Weekday'
    END AS day_category,

    COUNT(DISTINCT cal.date) AS total_days

FROM calendar cal

CROSS JOIN (
    SELECT 'United Kingdom' AS country
    UNION ALL
    SELECT 'Germany'
) c

LEFT JOIN holidays h
    ON cal.date = h.date
   AND c.country = h.country

GROUP BY
    c.country,
    day_category

ORDER BY
    c.country,
    day_category;

-- Sales by Country

SELECT
    country,
    day_category,
    COUNT(*) AS total_days,

    ROUND(AVG(daily_orders), 2) AS avg_orders_per_day,
    ROUND(AVG(daily_units), 2) AS avg_units_per_day,
    ROUND(AVG(daily_revenue), 2) AS avg_revenue_per_day

FROM (

    SELECT
        s.invoicedate,
        c.country,

        CASE
            WHEN h.holiday_name IS NOT NULL THEN 'Holiday'
            WHEN cal.daytype = 'Weekend' THEN 'Weekend'
            ELSE 'Weekday'
        END AS day_category,

        COUNT(DISTINCT s.invoice) AS daily_orders,
        SUM(s.quantity) AS daily_units,
        SUM(s.quantity * p.price) AS daily_revenue

    FROM sales s

    JOIN customers c
        ON s.customerid = c.customerid

    JOIN products p
        ON s.stockcode = p.stockcode

    JOIN calendar cal
        ON s.invoicedate = cal.date

    LEFT JOIN holidays h
        ON h.date = s.invoicedate
       AND h.country = c.country

    WHERE c.country IN ('United Kingdom', 'Germany')
      AND s.quantity > 0
      AND s.invoice NOT LIKE 'C%'

    GROUP BY
        s.invoicedate,
        c.country,
        day_category

) AS daily_sales

GROUP BY
    country,
    day_category

ORDER BY
    country,
    avg_revenue_per_day DESC;
-- Take count that the querys give the days that have sales if not  means that there is no sale
-- Depending on the country holidays have diferent behaviours, its needen a deeper look we can see in germany more avg sales in holidays and in GB they buy more in the week in both cases the weekwnd aren't good for sales.

-- 4 KPIS
-- MONTHLY METRICS
	SELECT
    YEAR(s.invoicedate) AS year,
    MONTH(s.invoicedate) AS month,

    COUNT(DISTINCT s.invoice) AS total_orders,

    SUM(s.quantity) AS total_units,

    SUM(s.quantity * p.price) AS total_revenue,

    ROUND(SUM(s.quantity * p.price) / COUNT(DISTINCT s.invoice), 2) AS avg_ticket,

    ROUND(SUM(s.quantity) / COUNT(DISTINCT s.invoice), 2) AS avg_units_per_order

FROM sales s

JOIN products p
    ON s.stockcode = p.stockcode

WHERE s.quantity > 0

GROUP BY
    YEAR(s.invoicedate),
    MONTH(s.invoicedate)

ORDER BY
    year,
    month;
    
    -- 5 Product s returned (Return Rate)
    SELECT
    p.stockcode,
    p.description,

    SUM(CASE
            WHEN s.quantity > 0 THEN s.quantity
            ELSE 0
        END) AS sold_units,

    SUM(CASE
            WHEN s.quantity < 0 THEN ABS(s.quantity)
            ELSE 0
        END) AS returned_units,

    ROUND(
        SUM(CASE
                WHEN s.quantity < 0 THEN ABS(s.quantity)
                ELSE 0
            END)
        /
        SUM(CASE
                WHEN s.quantity > 0 THEN s.quantity
                ELSE 0
            END)
        * 100, 2
    ) AS return_rate,

    ROUND(
        SUM(CASE
                WHEN s.quantity < 0 THEN ABS(s.quantity) * p.price
                ELSE 0
            END), 2
    ) AS returned_revenue

FROM sales s

JOIN products p
    ON s.stockcode = p.stockcode

GROUP BY
    p.stockcode,
    p.description

HAVING sold_units >= 100
   AND returned_units > 0

ORDER BY
    return_rate DESC

LIMIT 20;
