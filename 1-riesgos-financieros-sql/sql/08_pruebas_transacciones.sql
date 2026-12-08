-- ============================================================
-- Pruebas de la transacción: COMMIT y ROLLBACK (modifica datos: correr al final)
-- Proyecto: Sistema de Gestión de Riesgos Financieros
-- Motor: MariaDB 10.x / MySQL 8
-- ============================================================
USE riesgos_financieros;

-- PRUEBAS DE LA TRANSACCIÓN
SELECT '--- Prueba 1: compra válida (COMMIT)' AS paso;
CALL sp_registrar_posicion(2, 3, 2000, 95.00, '2025-06-30');

SELECT '--- Prueba 2: compra que rebasa el límite (ROLLBACK)' AS paso;
CALL sp_registrar_posicion(2, 3, 5000, 95.00, '2025-06-30');

SELECT '--- Prueba 3: portafolio que no existe (ROLLBACK)' AS paso;
CALL sp_registrar_posicion(99, 1, 100, 50.00, '2025-06-30');

SELECT '--- Prueba 4: cantidad negativa, la rechaza el CHECK (ROLLBACK)' AS paso;
CALL sp_registrar_posicion(1, 1, -100, 50.00, '2025-06-30');

SELECT '--- Solo la prueba 1 debe haberse guardado: 7 posiciones (6 originales + 1)' AS paso;
SELECT COUNT(*) AS total_posiciones FROM posicion;

SELECT '--- Prueba 5: transacción manual con ROLLBACK (borrar y deshacer)' AS paso;
SELECT COUNT(*) AS antes FROM posicion WHERE id_portafolio = 3;
START TRANSACTION;
DELETE FROM posicion WHERE id_portafolio = 3;
SELECT COUNT(*) AS dentro_de_la_transaccion FROM posicion WHERE id_portafolio = 3;
ROLLBACK;
SELECT COUNT(*) AS despues_del_rollback FROM posicion WHERE id_portafolio = 3;

SELECT '--- Prueba 6: transacción manual con COMMIT (mover una posición de portafolio)' AS paso;
START TRANSACTION;
UPDATE posicion SET id_portafolio = 2 WHERE id_posicion = 6;
COMMIT;
SELECT id_posicion, id_portafolio FROM posicion WHERE id_posicion = 6;
