-- ============================================================
-- 4 vistas, 2 índices y comparación EXPLAIN
-- Proyecto: Sistema de Gestión de Riesgos Financieros
-- Motor: MariaDB 10.x / MySQL 8
-- ============================================================
USE riesgos_financieros;

-- VISTAS (la fecha de corte 2025-06-30 se escribe solo aquí)
CREATE VIEW vw_posicion_valuada AS
SELECT po.id_posicion, po.id_portafolio, i.id_instrumento, i.ticker,
       po.cantidad,
       po.cantidad * po.precio_compra AS valor_costo,
       po.cantidad * pd.precio_cierre AS valor_mercado
FROM posicion po
JOIN instrumento i    ON i.id_instrumento = po.id_instrumento
JOIN precio_diario pd ON pd.id_instrumento = po.id_instrumento AND pd.fecha = '2025-06-30';

CREATE VIEW vw_resumen_portafolio AS
SELECT p.id_portafolio, p.nombre, p.limite_exposicion,
       SUM(v.valor_costo)   AS valor_costo,
       SUM(v.valor_mercado) AS valor_mercado,
       ROUND(SUM(v.valor_costo) * 100 / p.limite_exposicion, 2) AS pct_limite_usado
FROM portafolio p
JOIN vw_posicion_valuada v ON v.id_portafolio = p.id_portafolio
GROUP BY p.id_portafolio, p.nombre, p.limite_exposicion;

-- Saldo (EAD) y días de atraso de cada crédito, calculados con sus cuotas
CREATE VIEW vw_cartera AS
SELECT c.id_credito, cp.nombre AS contraparte, cp.sector, cal.codigo AS calificacion,
       cal.prob_incumplimiento AS pd, c.severidad_perdida AS lgd,
       c.monto - COALESCE(SUM(CASE WHEN p.fecha_pago IS NOT NULL THEN p.capital_cuota END), 0) AS saldo_ead,
       COALESCE(MAX(CASE WHEN p.fecha_pago IS NULL AND p.fecha_vencimiento <= '2025-06-30'
                         THEN DATEDIFF('2025-06-30', p.fecha_vencimiento) END), 0) AS dias_atraso
FROM credito c
JOIN contraparte cp  ON cp.id_contraparte  = c.id_contraparte
JOIN calificacion cal ON cal.id_calificacion = cp.id_calificacion
JOIN pago_credito p  ON p.id_credito = c.id_credito
GROUP BY c.id_credito, cp.nombre, cp.sector, cal.codigo, cal.prob_incumplimiento, c.severidad_perdida, c.monto;

-- Etapa de riesgo (estilo IFRS 9) y pérdida esperada = PD x LGD x EAD (PD = 1 si ya incumplió)
CREATE VIEW vw_perdida_esperada AS
SELECT id_credito, contraparte, sector, calificacion, saldo_ead, dias_atraso,
       CASE WHEN dias_atraso >= 90 THEN 3 WHEN dias_atraso >= 30 THEN 2 ELSE 1 END AS etapa,
       ROUND(CASE WHEN dias_atraso >= 90 THEN 1 ELSE pd END * lgd * saldo_ead, 2) AS perdida_esperada
FROM vw_cartera
WHERE saldo_ead > 0;                                    -- excluye créditos liquidados

-- ÍNDICES
CREATE INDEX idx_pago_vencimiento ON pago_credito (fecha_vencimiento, fecha_pago);
CREATE INDEX idx_posicion_fecha ON posicion (fecha_compra);

-- EXPLAIN: ¿el índice reduce las filas revisadas? (IGNORE INDEX lo desactiva para comparar)
EXPLAIN SELECT * FROM pago_credito IGNORE INDEX (idx_pago_vencimiento)
WHERE fecha_vencimiento BETWEEN '2025-06-01' AND '2025-06-30';
EXPLAIN SELECT * FROM pago_credito
WHERE fecha_vencimiento BETWEEN '2025-06-01' AND '2025-06-30';
