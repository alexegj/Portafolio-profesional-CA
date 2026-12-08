-- ============================================================
-- Consultas 8 a 15: riesgo de crédito
-- Proyecto: Sistema de Gestión de Riesgos Financieros
-- Motor: MariaDB 10.x / MySQL 8
-- ============================================================
USE riesgos_financieros;

-- =====================================================================
-- RIESGO DE CRÉDITO
-- =====================================================================

-- 8. Cartera por calificación: cuántos créditos y cuánto se debe
SELECT calificacion, COUNT(*) AS creditos, ROUND(SUM(saldo_ead), 2) AS saldo
FROM vw_perdida_esperada
GROUP BY calificacion
ORDER BY saldo DESC;

-- 9. Los 5 créditos con mayor pérdida esperada (PD x LGD x saldo)
SELECT id_credito, contraparte, calificacion, etapa, saldo_ead, perdida_esperada
FROM vw_perdida_esperada
ORDER BY perdida_esperada DESC
LIMIT 5;

-- 10. Cuotas vencidas sin pagar a la fecha de corte, por crédito
SELECT id_credito, COUNT(*) AS cuotas_vencidas, ROUND(SUM(monto_cuota), 2) AS monto_vencido,
       DATEDIFF('2025-06-30', MIN(fecha_vencimiento)) AS dias_atraso_max
FROM pago_credito
WHERE fecha_pago IS NULL AND fecha_vencimiento <= '2025-06-30'
GROUP BY id_credito
ORDER BY dias_atraso_max DESC;

-- 11. Cartera por etapa de riesgo (1 normal, 2 atraso de 30 a 89 días, 3 incumplimiento)
SELECT etapa, COUNT(*) AS creditos, ROUND(SUM(saldo_ead), 2) AS saldo, ROUND(SUM(perdida_esperada), 2) AS perdida_esperada
FROM vw_perdida_esperada
GROUP BY etapa
ORDER BY etapa;

-- 12. Concentración por sector, con porcentaje del total
SELECT sector, ROUND(SUM(saldo_ead), 2) AS saldo,
       ROUND(SUM(saldo_ead) * 100 / SUM(SUM(saldo_ead)) OVER (), 2) AS pct_cartera
FROM vw_perdida_esperada
GROUP BY sector
ORDER BY saldo DESC;

-- 13. Contrapartes que no tienen ningún crédito (LEFT JOIN + IS NULL)
SELECT cp.id_contraparte, cp.nombre
FROM contraparte cp
LEFT JOIN credito c ON c.id_contraparte = cp.id_contraparte
WHERE c.id_credito IS NULL;

-- 14. Créditos que pagan más tarde que el promedio de toda la cartera (subconsulta)
SELECT id_credito, ROUND(AVG(DATEDIFF(fecha_pago, fecha_vencimiento)), 1) AS atraso_promedio_dias
FROM pago_credito
WHERE fecha_pago IS NOT NULL
GROUP BY id_credito
HAVING AVG(DATEDIFF(fecha_pago, fecha_vencimiento)) >
       (SELECT AVG(DATEDIFF(fecha_pago, fecha_vencimiento)) FROM pago_credito WHERE fecha_pago IS NOT NULL)
ORDER BY atraso_promedio_dias DESC;

-- 15. Resumen ejecutivo: totales de crédito y de mercado en una sola fila
SELECT (SELECT COUNT(*) FROM vw_perdida_esperada)                      AS creditos_activos,
       (SELECT ROUND(SUM(saldo_ead), 2) FROM vw_perdida_esperada)       AS cartera,
       (SELECT ROUND(SUM(perdida_esperada), 2) FROM vw_perdida_esperada) AS perdida_esperada,
       (SELECT ROUND(SUM(valor_mercado), 2) FROM vw_posicion_valuada)    AS valor_portafolios;
