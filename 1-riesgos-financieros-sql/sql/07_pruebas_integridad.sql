-- ============================================================
-- Pruebas de integridad: se intenta meter datos INVÁLIDOS a propósito.
-- La base de datos debe rechazar TODAS las operaciones (8 errores esperados).
-- Se ejecuta con --force para que continúe después de cada error.
-- Motor: MariaDB 10.x / MySQL 8
-- ============================================================
USE riesgos_financieros;

SELECT '1. RFC repetido (esperado: error 1062 UNIQUE)' AS prueba;
INSERT INTO contraparte (nombre, rfc, sector, id_calificacion)
VALUES ('Empresa Duplicada', 'GIA010203AB1', 'Industria', 1);

SELECT '2. Calificación inexistente id 99 (esperado: error 1452 FOREIGN KEY)' AS prueba;
INSERT INTO contraparte (nombre, rfc, sector, id_calificacion)
VALUES ('Empresa Fantasma', 'FAN010101AA1', 'Industria', 99);

SELECT '3. Crédito con monto negativo (esperado: CHECK ck_cred_monto)' AS prueba;
INSERT INTO credito (id_contraparte, monto, tasa_anual, plazo_meses, fecha_inicio, severidad_perdida)
VALUES (1, -500, 0.10, 12, '2025-06-01', 0.40);

SELECT '4. Crédito con tasa de 150% (esperado: CHECK ck_cred_tasa)' AS prueba;
INSERT INTO credito (id_contraparte, monto, tasa_anual, plazo_meses, fecha_inicio, severidad_perdida)
VALUES (1, 100000, 1.5, 12, '2025-06-01', 0.40);

SELECT '5. Probabilidad de incumplimiento de 1.7 (esperado: CHECK ck_calif_pd)' AS prueba;
INSERT INTO calificacion (codigo, prob_incumplimiento) VALUES ('ZZ', 1.7);

SELECT '6. Cuota con capital mayor al monto de la cuota (esperado: CHECK ck_pago_capital)' AS prueba;
INSERT INTO pago_credito (id_credito, num_cuota, fecha_vencimiento, monto_cuota, capital_cuota, fecha_pago)
VALUES (1, 13, '2025-11-10', 1000, 5000, NULL);

SELECT '7. Segundo precio para el mismo instrumento y día (esperado: error 1062 PRIMARY)' AS prueba;
INSERT INTO precio_diario (id_instrumento, fecha, precio_cierre) VALUES (1, '2025-06-02', 60.0000);

SELECT '8. Borrar una calificación que usan contrapartes (esperado: error 1451 FOREIGN KEY)' AS prueba;
DELETE FROM calificacion WHERE id_calificacion = 1;

SELECT '--- Fin: las 8 operaciones deben haber fallado; la base no cambió ---' AS fin;
SELECT (SELECT COUNT(*) FROM contraparte) AS contrapartes,
       (SELECT COUNT(*) FROM credito)     AS creditos,
       (SELECT COUNT(*) FROM calificacion) AS calificaciones,
       (SELECT COUNT(*) FROM precio_diario) AS precios;
