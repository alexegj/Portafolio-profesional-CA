-- ============================================================
-- Consultas 1 a 7: riesgo de mercado
-- Proyecto: Sistema de Gestión de Riesgos Financieros
-- Motor: MariaDB 10.x / MySQL 8
-- ============================================================
USE riesgos_financieros;

-- =====================================================================
-- RIESGO DE MERCADO
-- =====================================================================

-- 1. Valor de cada portafolio y porcentaje de su límite que ya usa
SELECT nombre, limite_exposicion, ROUND(valor_costo, 2) AS valor_costo, pct_limite_usado
FROM vw_resumen_portafolio
ORDER BY pct_limite_usado DESC;

-- 2. Ganancia o pérdida no realizada de cada posición
SELECT p.nombre AS portafolio, v.ticker, v.cantidad,
       ROUND(v.valor_costo, 2) AS valor_costo, ROUND(v.valor_mercado, 2) AS valor_mercado,
       ROUND(v.valor_mercado - v.valor_costo, 2) AS ganancia
FROM vw_posicion_valuada v
JOIN portafolio p ON p.id_portafolio = v.id_portafolio
ORDER BY ganancia;

-- 3. Volatilidad de cada instrumento (rendimientos logarítmicos diarios con LAG)
WITH rend AS (
    SELECT id_instrumento,
           LN(precio_cierre / LAG(precio_cierre) OVER (PARTITION BY id_instrumento ORDER BY fecha)) AS r
    FROM precio_diario
)
SELECT i.ticker, ROUND(STDDEV_SAMP(r.r), 5) AS vol_diaria, ROUND(STDDEV_SAMP(r.r) * SQRT(252), 4) AS vol_anual
FROM rend r
JOIN instrumento i ON i.id_instrumento = r.id_instrumento
WHERE r.r IS NOT NULL
GROUP BY i.ticker
ORDER BY vol_diaria DESC;

-- 4. Valor en Riesgo (VaR) a 1 día con 95% de confianza: valor x 1.645 x volatilidad diaria
WITH rend AS (
    SELECT id_instrumento,
           LN(precio_cierre / LAG(precio_cierre) OVER (PARTITION BY id_instrumento ORDER BY fecha)) AS r
    FROM precio_diario
), vol AS (
    SELECT id_instrumento, STDDEV_SAMP(r) AS vol_diaria FROM rend WHERE r IS NOT NULL GROUP BY id_instrumento
)
SELECT p.nombre AS portafolio, ROUND(SUM(v.valor_mercado), 2) AS valor_mercado,
       ROUND(SUM(v.valor_mercado * 1.645 * vol.vol_diaria), 2) AS var_95_1dia,
       ROUND(SUM(v.valor_mercado * 1.645 * vol.vol_diaria) * 100 / SUM(v.valor_mercado), 2) AS var_pct
FROM vw_posicion_valuada v
JOIN vol ON vol.id_instrumento = v.id_instrumento
JOIN portafolio p ON p.id_portafolio = v.id_portafolio
GROUP BY p.nombre
ORDER BY var_pct DESC;

-- 5. Concentración: qué porcentaje de cada portafolio es cada instrumento (función de ventana)
SELECT p.nombre AS portafolio, v.ticker, ROUND(SUM(v.valor_mercado), 2) AS valor,
       ROUND(SUM(v.valor_mercado) * 100 / SUM(SUM(v.valor_mercado)) OVER (PARTITION BY p.id_portafolio), 2) AS pct_portafolio
FROM vw_posicion_valuada v
JOIN portafolio p ON p.id_portafolio = v.id_portafolio
GROUP BY p.id_portafolio, p.nombre, v.ticker
ORDER BY p.nombre, pct_portafolio DESC;

-- 6. Portafolios que ya usan 80% o más de su límite
SELECT nombre, pct_limite_usado
FROM vw_resumen_portafolio
WHERE pct_limite_usado >= 80;

-- 7. Peor caída de un solo día de cada instrumento (ROW_NUMBER)
WITH cambios AS (
    SELECT id_instrumento, fecha,
           precio_cierre / LAG(precio_cierre) OVER (PARTITION BY id_instrumento ORDER BY fecha) - 1 AS r
    FROM precio_diario
), orden AS (
    SELECT id_instrumento, fecha, r,
           ROW_NUMBER() OVER (PARTITION BY id_instrumento ORDER BY r) AS rn
    FROM cambios WHERE r IS NOT NULL
)
SELECT i.ticker, o.fecha, ROUND(o.r * 100, 2) AS caida_pct
FROM orden o
JOIN instrumento i ON i.id_instrumento = o.id_instrumento
WHERE o.rn = 1
ORDER BY caida_pct;
