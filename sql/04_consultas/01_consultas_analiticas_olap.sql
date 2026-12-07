-- 01_consultas_analiticas_olap.sql: 5 consultas sobre Capa Oro con OLAP y funciones de ventana (R5)
USE DW_AgroExport;
GO

-- C1 (Decision D1/D2) | ROLLUP: Facturacion y volumen con subtotales por Familia y Gran Total
SELECT
    ISNULL(p.familia_producto, N'=== TOTAL GENERAL ===') AS familia_producto,
    CASE WHEN GROUPING(p.familia_producto) = 1 THEN N'Todas'
         WHEN GROUPING(p.commodity_cmo_ref) = 1 THEN N'-- Subtotal Familia'
         ELSE p.commodity_cmo_ref END                    AS grupo_referencia,
    CAST(SUM(f.valor_fob_usd) / 1000000.0 AS DECIMAL(18,2)) AS valor_musd,
    CAST(SUM(ISNULL(f.cantidad_mt, 0)) / 1000.0 AS DECIMAL(18,2)) AS miles_mt
FROM gold.fact_exportaciones f
INNER JOIN gold.dim_producto p ON f.producto_sk = p.producto_sk
GROUP BY ROLLUP(p.familia_producto, p.commodity_cmo_ref)
ORDER BY GROUPING(p.familia_producto), p.familia_producto, GROUPING(p.commodity_cmo_ref), valor_musd DESC;
GO

-- C2 (Decision D2) | CUBE: Matriz multidimensional Region Destino x Anio con todos los subtotales
SELECT
    ISNULL(r.nombre_region_fao, N'[TODAS LAS REGIONES]')         AS region_destino,
    ISNULL(CAST(d.anio AS NVARCHAR(10)), N'[ACUMULADO 2021-25]') AS anio,
    CAST(SUM(f.valor_fob_usd) / 1000000.0 AS DECIMAL(18,2))      AS exportaciones_musd
FROM gold.fact_exportaciones f
INNER JOIN gold.dim_region_destino r ON f.region_sk = r.region_sk
INNER JOIN gold.dim_fecha d          ON f.fecha_sk = d.fecha_sk
GROUP BY CUBE(r.nombre_region_fao, d.anio)
ORDER BY GROUPING(r.nombre_region_fao), r.nombre_region_fao, GROUPING(d.anio), anio;
GO

-- C3 (Decision D1) | LAG + Media Movil: Variacion mensual, interanual (YoY) y promedio movil 3M
WITH mensual AS (
    SELECT d.fecha, d.anio_mes, CAST(SUM(f.valor_fob_usd) / 1000000.0 AS DECIMAL(18,2)) AS musd
    FROM gold.fact_exportaciones f
    INNER JOIN gold.dim_fecha d ON f.fecha_sk = d.fecha_sk
    GROUP BY d.fecha, d.anio_mes
)
SELECT
    anio_mes,
    musd,
    LAG(musd, 12) OVER (ORDER BY fecha) AS musd_anio_ant,
    CAST((musd - LAG(musd, 12) OVER (ORDER BY fecha)) * 100.0 / NULLIF(LAG(musd, 12) OVER (ORDER BY fecha), 0) AS DECIMAL(10,2)) AS var_yoy_pct,
    CAST(AVG(musd) OVER (ORDER BY fecha ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS DECIMAL(18,2)) AS media_movil_3m
FROM mensual
ORDER BY fecha;
GO

-- C4 (Decision D2) | RANK + SUM OVER: Top 5 productos por Region Destino y % de participacion regional
WITH ventas AS (
    SELECT r.nombre_region_fao, p.nombre_producto, CAST(SUM(f.valor_fob_usd) / 1000000.0 AS DECIMAL(18,2)) AS musd
    FROM gold.fact_exportaciones f
    INNER JOIN gold.dim_region_destino r ON f.region_sk = r.region_sk
    INNER JOIN gold.dim_producto p       ON f.producto_sk = p.producto_sk
    GROUP BY r.nombre_region_fao, p.nombre_producto
),
ranked AS (
    SELECT *,
        RANK() OVER (PARTITION BY nombre_region_fao ORDER BY musd DESC) AS ranking,
        CAST(musd * 100.0 / SUM(musd) OVER (PARTITION BY nombre_region_fao) AS DECIMAL(10,2)) AS share_region_pct
    FROM ventas
)
SELECT * FROM ranked WHERE ranking <= 5 ORDER BY nombre_region_fao, ranking;
GO

-- C5 (Decision D3) | NTILE(4): Cuartiles de riesgo de venta bajo precio internacional CMO
WITH riesgo AS (
    SELECT
        p.commodity_cmo_ref,
        r.nombre_region_fao,
        COUNT(*) AS embarques,
        CAST(AVG(CAST(f.bajo_mercado_flag AS DECIMAL(10,4))) * 100.0 AS DECIMAL(10,2)) AS pct_bajo_mercado,
        CAST(AVG(f.diferencial_usd_mt) AS DECIMAL(18,2)) AS dif_media_usd_mt
    FROM gold.fact_exportaciones f
    INNER JOIN gold.dim_producto p       ON f.producto_sk = p.producto_sk
    INNER JOIN gold.dim_region_destino r ON f.region_sk = r.region_sk
    WHERE f.bajo_mercado_flag IS NOT NULL
    GROUP BY p.commodity_cmo_ref, r.nombre_region_fao
    HAVING COUNT(*) >= 12
)
SELECT *, NTILE(4) OVER (ORDER BY pct_bajo_mercado DESC) AS cuartil_riesgo
FROM riesgo
ORDER BY pct_bajo_mercado DESC;
GO
