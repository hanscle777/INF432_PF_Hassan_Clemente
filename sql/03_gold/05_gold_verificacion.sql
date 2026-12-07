-- 05_gold_verificacion.sql: Segunda carga consecutiva (idempotencia), miembro -1 y 0 huerfanos (R4)
USE DW_AgroExport;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

EXEC gold.sp_cargar_gold;
GO

SELECT 'gold.dim_fecha'          AS tabla, COUNT(*) AS filas FROM gold.dim_fecha          UNION ALL
SELECT 'gold.dim_producto'       AS tabla, COUNT(*) AS filas FROM gold.dim_producto       UNION ALL
SELECT 'gold.dim_region_destino' AS tabla, COUNT(*) AS filas FROM gold.dim_region_destino UNION ALL
SELECT 'gold.dim_unidad_medida'  AS tabla, COUNT(*) AS filas FROM gold.dim_unidad_medida  UNION ALL
SELECT 'gold.fact_exportaciones' AS tabla, COUNT(*) AS filas FROM gold.fact_exportaciones;

SELECT lote_id, proceso, filas_leidas, filas_cargadas, suma_origen, suma_destino, diferencia_suma
FROM ctl.cifras_control WHERE capa = 'GOLD';
GO
