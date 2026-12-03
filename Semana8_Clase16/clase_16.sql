-- =========================================
-- Clase 16 - Gráfico en Metabase
-- KPI: Ventas totales por categoría de producto
-- Schema: northwind_olap (modelo estrella de la Clase 15)
-- =========================================

SELECT p.category_name, SUM(f.total_amount) AS total_ventas
FROM northwind_olap.fact_sales f
JOIN northwind_olap.dim_product p ON f.product_id = p.product_id
GROUP BY p.category_name
ORDER BY total_ventas DESC;

-- Gráfico elegido: barras
-- Justificación:
-- Elegí un gráfico de barras porque compara un valor (ventas) entre categorías distintas.
-- Al ordenarlas de mayor a menor se ve de un vistazo qué categorías venden más y cuáles menos.
-- Una torta con 8 porciones sería más difícil de leer, y una línea sirve para tiempo, no para categorías.