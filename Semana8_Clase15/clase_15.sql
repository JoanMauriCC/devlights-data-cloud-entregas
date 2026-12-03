-- Semana 8 · Clase 15 · Tarea — Desnormalización de Northwind (modelo estrella)
-- Joan Mauri

-- =========================================
-- Paso 1: schema analítico (separado de public)
-- =========================================
CREATE SCHEMA IF NOT EXISTS northwind_olap;

-- =========================================
-- Paso 2: tabla de hechos (cada fila = una línea de pedido)
-- =========================================
CREATE TABLE northwind_olap.fact_sales AS
SELECT
    od.order_id,
    o.order_date,
    o.customer_id,
    o.employee_id,
    o.ship_via AS shipper_id,
    od.product_id,
    od.quantity,
    od.unit_price,
    od.discount,
    (od.quantity * od.unit_price * (1 - od.discount))::numeric(10,2) AS total_amount
FROM public.order_details od
JOIN public.orders o ON od.order_id = o.order_id;


-- =========================================
-- Paso 3: dimensiones
-- =========================================
--¿Quién compra?
CREATE TABLE northwind_olap.dim_customer AS
SELECT customer_id, company_name, contact_name, country, city, region
FROM public.customers;

--¿Qué se vende? (desnormalizada: producto + categoría + proveedor en una sola tabla)
CREATE TABLE northwind_olap.dim_product AS
SELECT p.product_id, p.product_name, c.category_name, s.company_name AS supplier_name
FROM public.products p
LEFT JOIN public.categories c ON p.category_id = c.category_id
LEFT JOIN public.suppliers s  ON p.supplier_id = s.supplier_id;

--¿Quién vende?
CREATE TABLE northwind_olap.dim_employee AS
SELECT employee_id, first_name, last_name, title, city, country
FROM public.employees;

--¿Cómo se envía?
CREATE TABLE northwind_olap.dim_shipper AS
SELECT shipper_id, company_name AS shipper_name
FROM public.shippers;

--¿Cuándo? (una fila por cada fecha con pedidos)
CREATE TABLE northwind_olap.dim_date AS
SELECT DISTINCT
    order_date AS date_key,
    EXTRACT(YEAR FROM order_date)::int    AS year,
    EXTRACT(QUARTER FROM order_date)::int AS quarter,
    EXTRACT(MONTH FROM order_date)::int   AS month,
    TO_CHAR(order_date, 'FMMonth')        AS month_name,
    EXTRACT(DAY FROM order_date)::int     AS day,
    EXTRACT(DOW FROM order_date)::int     AS weekday,
    TO_CHAR(order_date, 'FMDay')          AS weekday_name
FROM public.orders
WHERE order_date IS NOT NULL;

-- =========================================
-- Paso 4: PK en las dimensiones y FK desde la tabla de hechos (para que el DER muestre la estrella)
-- =========================================
ALTER TABLE northwind_olap.dim_customer ADD PRIMARY KEY (customer_id);
ALTER TABLE northwind_olap.dim_product  ADD PRIMARY KEY (product_id);
ALTER TABLE northwind_olap.dim_employee ADD PRIMARY KEY (employee_id);
ALTER TABLE northwind_olap.dim_shipper  ADD PRIMARY KEY (shipper_id);
ALTER TABLE northwind_olap.dim_date     ADD PRIMARY KEY (date_key);

ALTER TABLE northwind_olap.fact_sales ADD FOREIGN KEY (customer_id) REFERENCES northwind_olap.dim_customer(customer_id);
ALTER TABLE northwind_olap.fact_sales ADD FOREIGN KEY (product_id)  REFERENCES northwind_olap.dim_product(product_id);
ALTER TABLE northwind_olap.fact_sales ADD FOREIGN KEY (employee_id) REFERENCES northwind_olap.dim_employee(employee_id);
ALTER TABLE northwind_olap.fact_sales ADD FOREIGN KEY (shipper_id)  REFERENCES northwind_olap.dim_shipper(shipper_id);
ALTER TABLE northwind_olap.fact_sales ADD FOREIGN KEY (order_date)  REFERENCES northwind_olap.dim_date(date_key);