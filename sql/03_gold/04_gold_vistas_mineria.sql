-- 04_gold_vistas_mineria.sql: 3 vistas en Capa Oro para lectura de Python (R5 y R6)
USE DW_AgroExport;
GO

-- 1. Serie mensual para Prophet y ARIMA (60 meses: 2021-2025)
CREATE OR ALTER VIEW gold.vw_serie_mensual AS
SELECT
    f.fecha_sk,
    d.fecha AS ds,
    CAST(SUM(f.valor_fob_usd) / 1000000.0 AS DECIMAL(18,4)) AS y
FROM gold.fact_exportaciones f
INNER JOIN gold.dim_fecha d ON f.fecha_sk = d.fecha_sk
GROUP BY f.fecha_sk, d.fecha;
GO

-- 2. Resumen Region x Producto para K-Means (Decision 2)
CREATE OR ALTER VIEW gold.vw_kmeans_mercados AS
SELECT
    f.region_sk,
    r.nombre_region_fao,
    f.producto_sk,
    p.nombre_producto,
    p.familia_producto,
    COUNT(DISTINCT f.fecha_sk) AS meses_activos,
    CAST(SUM(f.valor_fob_usd) / 1000000.0 AS DECIMAL(18,4)) AS valor_total_musd,
    CAST(SUM(f.cantidad_mt) AS DECIMAL(18,4)) AS volumen_total_mt,
    CAST(SUM(f.valor_fob_usd) / NULLIF(SUM(f.cantidad_mt), 0) AS DECIMAL(18,4)) AS precio_prom_usd_mt,
    CAST(ISNULL(STDEV(f.valor_fob_usd), 0) / NULLIF(AVG(f.valor_fob_usd), 0) AS DECIMAL(18,4)) AS coef_variacion
FROM gold.fact_exportaciones f
INNER JOIN gold.dim_region_destino r ON f.region_sk = r.region_sk
INNER JOIN gold.dim_producto p       ON f.producto_sk = p.producto_sk
WHERE f.cantidad_mt > 0 AND f.valor_fob_usd > 0
GROUP BY f.region_sk, r.nombre_region_fao, f.producto_sk, p.nombre_producto, p.familia_producto
HAVING COUNT(DISTINCT f.fecha_sk) >= 6;
GO

-- 3. Operaciones con benchmark internacional CMO para Arbol de Decision (Decision 3, sin data leakage)
CREATE OR ALTER VIEW gold.vw_arbol_riesgo AS
WITH ref_mensual AS (
    SELECT
        p.commodity_cmo_ref,
        f.fecha_sk,
        MAX(f.precio_cmo_usd_mt) AS cmo_actual,
        LAG(MAX(f.precio_cmo_usd_mt)) OVER (PARTITION BY p.commodity_cmo_ref ORDER BY f.fecha_sk) AS cmo_previo
    FROM gold.fact_exportaciones f
    INNER JOIN gold.dim_producto p ON f.producto_sk = p.producto_sk
    WHERE f.precio_cmo_usd_mt IS NOT NULL
    GROUP BY p.commodity_cmo_ref, f.fecha_sk
)
SELECT
    f.exportacion_id,
    f.fecha_sk,
    d.mes,
    d.es_cosecha_eeuu,
    f.region_sk,
    r.nombre_region_fao,
    r.num_paises_iso,
    f.producto_sk,
    p.familia_producto,
    p.commodity_cmo_ref,
    f.cantidad_mt AS volumen_mt,
    f.precio_cmo_usd_mt,
    CAST(ISNULL((rm.cmo_actual - rm.cmo_previo) * 100.0 / NULLIF(rm.cmo_previo, 0), 0) AS DECIMAL(18,4)) AS var_cmo_pct,
    CAST(f.bajo_mercado_flag AS TINYINT) AS target_bajo_mercado
FROM gold.fact_exportaciones f
INNER JOIN gold.dim_fecha d          ON f.fecha_sk = d.fecha_sk
INNER JOIN gold.dim_region_destino r ON f.region_sk = r.region_sk
INNER JOIN gold.dim_producto p       ON f.producto_sk = p.producto_sk
LEFT JOIN ref_mensual rm             ON rm.commodity_cmo_ref = p.commodity_cmo_ref AND rm.fecha_sk = f.fecha_sk
WHERE f.bajo_mercado_flag IS NOT NULL AND f.cantidad_mt > 0;
GO
