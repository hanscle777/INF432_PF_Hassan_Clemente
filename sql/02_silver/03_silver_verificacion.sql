-- 03_silver_verificacion.sql: Conteos de las 4 tablas Plata, rechazos y cifras de control
USE DW_AgroExport;
GO

SELECT 'silver.faostat_items'      AS tabla, COUNT(*) AS filas FROM silver.faostat_items      UNION ALL
SELECT 'silver.faostat_regiones'   AS tabla, COUNT(*) AS filas FROM silver.faostat_regiones   UNION ALL
SELECT 'silver.cmo_precios'        AS tabla, COUNT(*) AS filas FROM silver.cmo_precios        UNION ALL
SELECT 'silver.usda_exportaciones' AS tabla, COUNT(*) AS filas FROM silver.usda_exportaciones;

SELECT regla_calidad, COUNT(*) AS filas_rechazadas
FROM ctl.rechazos_calidad
WHERE lote_id = (SELECT MAX(lote_id) FROM ctl.etl_lote_log WHERE capa = 'SILVER')
GROUP BY regla_calidad;

SELECT proceso, filas_leidas, filas_rechazadas, filas_cargadas, suma_origen, suma_destino, diferencia_suma
FROM ctl.cifras_control
WHERE lote_id = (SELECT MAX(lote_id) FROM ctl.etl_lote_log WHERE capa = 'SILVER');
GO
