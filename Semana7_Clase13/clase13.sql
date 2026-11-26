-- Semana 7 · Clase 13 · Tarea — SQL avanzado sobre el minimercado
-- Joan Mauri

-- ---------- VISTAS ----------

--Ejercicio 1
--Crear la vista vista_detalle_ventas con una fila por cada producto vendido: id de la venta, fecha, nombre del cliente, método de pago, producto, proveedor, cantidad, precio unitario y subtotal (cantidad * precio_unitario).
CREATE OR REPLACE VIEW vista_detalle_ventas AS
SELECT
    v.id AS venta_id,
    v.fecha,
    c.nombre AS cliente,
    mp.nombre AS metodo_pago,
    p.nombre AS producto,
    pr.nombre AS proveedor,
    vp.cantidad,
    vp.precio_unitario,
    (vp.cantidad * vp.precio_unitario) AS subtotal
FROM ventas v
JOIN clientes c ON c.id = v.cliente_id
JOIN metodos_pago mp ON mp.id = v.metodo_pago_id
JOIN venta_productos vp ON vp.venta_id = v.id
JOIN productos p ON p.id = vp.producto_id
JOIN proveedores pr ON pr.id = p.proveedor_id;

SELECT * FROM vista_detalle_ventas;

--Ejercicio 2
--Usando vista_detalle_ventas:
--a) Mostrar el total gastado por cada cliente, de mayor a menor.
--b) Mostrar los productos más vendidos (unidades), de mayor a menor.

--a) Total gastado por cada cliente
SELECT cliente, SUM(subtotal) AS gasto_total
FROM vista_detalle_ventas
GROUP BY cliente
ORDER BY gasto_total DESC;

--b) Productos más vendidos (unidades)
SELECT producto, SUM(cantidad) AS unidades
FROM vista_detalle_ventas
GROUP BY producto
ORDER BY unidades DESC;

--Ejercicio 3
--Crear la vista vista_stock_bajo con los productos que tienen menos de 10 unidades en stock: id, nombre, stock, nombre del proveedor y teléfono del proveedor. Consultarla ordenada por stock.
CREATE OR REPLACE VIEW vista_stock_bajo AS
SELECT p.id, p.nombre, p.stock, pr.nombre AS proveedor, pr.telefono AS telefono_proveedor
FROM productos p
JOIN proveedores pr ON pr.id = p.proveedor_id
WHERE p.stock < 10;

SELECT * FROM vista_stock_bajo ORDER BY stock;

--Ejercicio 4
--Crear la vista materializada mv_ventas_por_mes con: mes, cantidad de ventas y total vendido. Consultarla, insertar una venta nueva, volver a consultarla (¿cambió?), hacer REFRESH y consultarla otra vez.
CREATE MATERIALIZED VIEW mv_ventas_por_mes AS
SELECT DATE_TRUNC('month', fecha)::date AS mes,
       COUNT(*) AS cantidad_ventas,
       SUM(total) AS total_vendido
FROM ventas
GROUP BY 1;

--1) Consultarla
SELECT * FROM mv_ventas_por_mes ORDER BY mes;

--2) Insertar una venta nueva
INSERT INTO ventas (cliente_id, metodo_pago_id, fecha, total)
VALUES (1, 3, NOW(), 5000);

--3) Volver a consultarla
SELECT * FROM mv_ventas_por_mes ORDER BY mes;
--¿Cambió? NO. La vista materializada guarda el resultado como una "foto" del momento en que se creó.
--Aunque la venta nueva ya está en la tabla ventas, la vista sigue mostrando 11 meses: no se actualiza sola.

--4) Refrescarla
REFRESH MATERIALIZED VIEW mv_ventas_por_mes;

--5) Consultarla otra vez
SELECT * FROM mv_ventas_por_mes ORDER BY mes;
--Ahora SÍ aparece el mes 2026-11: REFRESH vuelve a ejecutar el SELECT y guarda el resultado nuevo.


-- ---------- ÍNDICES ----------

--Ejercicio 5
--Listar los índices que tiene la base consultando pg_indexes. ¿Qué columnas ya tienen índice y por qué?
SELECT tablename, indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public'
ORDER BY tablename;

--Respuesta: hay 7 índices y todos los creó PostgreSQL automáticamente.
--6 son de las PRIMARY KEY (terminan en _pkey): el id de cada tabla y la PK compuesta (venta_id, producto_id) de venta_productos.
--1 es del UNIQUE de clientes.email (clientes_email_key).
--PostgreSQL crea un índice para cada PK y UNIQUE porque necesita verificar rápido que los valores no se repitan.
--Las FK (cliente_id, metodo_pago_id, producto_id, proveedor_id) NO tienen índice automático.


--Ejercicio 6
--Crear una tabla prueba_indices con 1 millón de filas (id, cliente_id, fecha, total) usando generate_series y random(). Ejecutar EXPLAIN ANALYZE de una búsqueda por cliente_id, crear un índice sobre esa columna y volver a ejecutarlo. Anotar en un comentario los dos Execution Time y el tipo de scan de cada uno. Al terminar, borrar la tabla.
CREATE TABLE prueba_indices AS
SELECT
    n AS id,
    (random() * 1000)::int + 1 AS cliente_id,
    DATE '2025-01-01' + (random() * 365)::int AS fecha,
    round((random() * 500)::numeric, 2) AS total
FROM generate_series(1, 1000000) AS n;

--Sin índice
EXPLAIN ANALYZE
SELECT * FROM prueba_indices WHERE cliente_id = 500;
--Resultado: Parallel Seq Scan (recorre todo el millón de filas) · Execution Time: 1056.573 ms

CREATE INDEX idx_prueba_cliente ON prueba_indices(cliente_id);

--Con índice
EXPLAIN ANALYZE
SELECT * FROM prueba_indices WHERE cliente_id = 500;
--Resultado: Bitmap Index Scan + Bitmap Heap Scan (usa el índice y lee solo las páginas necesarias) · Execution Time: 414.985 ms

--Conclusión: con el índice, PostgreSQL ya no recorre toda la tabla: va directo a las 926 filas del cliente 500.

DROP TABLE prueba_indices; 

--Ejercicio 7
--Crear índices en el minimercado para ventas.cliente_id, venta_productos.producto_id y ventas.fecha. Verificar con pg_indexes que se hayan creado.
CREATE INDEX idx_ventas_cliente ON ventas(cliente_id);
CREATE INDEX idx_venta_productos_producto ON venta_productos(producto_id);
CREATE INDEX idx_ventas_fecha ON ventas(fecha);

SELECT tablename, indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public'
ORDER BY tablename;
--Ahora hay 10 índices: los 7 automáticos (PK y UNIQUE) más los 3 nuevos sobre las FK y la fecha.
--Sirven para acelerar los JOIN (cliente_id, producto_id) y los filtros por fecha.

-- ---------- FUNCIONES Y PROCEDIMIENTOS ----------

--Ejercicio 8
--Crear la función fn_total_gastado(p_cliente_id INT) que devuelva el total gastado por un cliente, o 0 si nunca compró. Usarla para listar todos los clientes con su total gastado, de mayor a menor.
CREATE OR REPLACE FUNCTION fn_total_gastado(p_cliente_id INT)
RETURNS NUMERIC
LANGUAGE sql
AS $$
    SELECT COALESCE(SUM(vp.cantidad * vp.precio_unitario), 0)
    FROM ventas v
    JOIN venta_productos vp ON vp.venta_id = v.id
    WHERE v.cliente_id = p_cliente_id;
$$;

SELECT nombre, fn_total_gastado(id) AS total_gastado
FROM clientes
ORDER BY total_gastado DESC;

--Ejercicio 9
--Crear el procedimiento sp_aumentar_precios(p_proveedor_id INT, p_porcentaje NUMERIC) que aumente en ese porcentaje el precio de todos los productos del proveedor y muestre con RAISE NOTICE cuántos productos se actualizaron. Probarlo aumentando 10 % los productos de "Lácteos del Valle" (mostrar los precios antes y después).
CREATE OR REPLACE PROCEDURE sp_aumentar_precios(p_proveedor_id INT, p_porcentaje NUMERIC)
LANGUAGE plpgsql
AS $$
DECLARE
    v_filas INT;
BEGIN
    UPDATE productos
    SET precio = ROUND(precio * (1 + p_porcentaje / 100), 2)
    WHERE proveedor_id = p_proveedor_id;

    GET DIAGNOSTICS v_filas = ROW_COUNT;
    RAISE NOTICE 'Se actualizaron % productos', v_filas;
END;
$$;

--Lácteos del Valle es el proveedor con id 8
SELECT nombre, precio FROM productos WHERE proveedor_id = 8 ORDER BY nombre;   --antes
CALL sp_aumentar_precios(8, 10);                                               --NOTICE: Se actualizaron 6 productos
SELECT nombre, precio FROM productos WHERE proveedor_id = 8 ORDER BY nombre;   --después (ej. Leche Entera: 1.50 → 1.65)

-- ---------- TRIGGERS ----------

--Ejercicio 10
--Crear el trigger trg_descontar_stock: después de cada INSERT en venta_productos, descontar la cantidad vendida del stock del producto. Probarlo creando una venta nueva (usar RETURNING id) y agregándole la Leche Entera; mostrar el stock antes y después.
CREATE OR REPLACE FUNCTION fn_descontar_stock()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE productos
    SET stock = stock - NEW.cantidad
    WHERE id = NEW.producto_id;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_descontar_stock
AFTER INSERT ON venta_productos
FOR EACH ROW
EXECUTE FUNCTION fn_descontar_stock();

SELECT id, nombre, stock FROM productos WHERE id = 1;   --Leche Entera antes: 100

INSERT INTO ventas (cliente_id, metodo_pago_id)
VALUES (1, 3)
RETURNING id;                                           --devuelve el id de la venta nueva (en mi base: 153)

INSERT INTO venta_productos (venta_id, producto_id, cantidad, precio_unitario)
VALUES (153, 1, 3, 1.65);

SELECT id, nombre, stock FROM productos WHERE id = 1;   --Leche Entera después: 97

--Ejercicio 11
--Intentar agregar a esa venta el Jamón Cocido, que tiene stock 0. ¿Qué pasa? ¿Se guardó la línea en venta_productos? Explicarlo en un comentario.
INSERT INTO venta_productos (venta_id, producto_id, cantidad, precio_unitario)
VALUES (153, 25, 2, 3.10);
--ERROR: new row for relation "productos" violates check constraint "productos_stock_check"

SELECT * FROM venta_productos WHERE venta_id = 153;     --solo aparece la Leche Entera

--Respuesta: el trigger intenta dejar el stock del Jamón Cocido en -2, y el CHECK (stock >= 0) de productos lo impide.
--Falla TODO: tampoco se guarda la línea en venta_productos, porque el INSERT y el trigger son una sola operación (si una parte falla, se deshace todo).




