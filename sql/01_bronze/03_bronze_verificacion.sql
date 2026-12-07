-- 03_bronze_verificacion.sql: Conteo de las 4 fuentes en Bronce
USE DW_AgroExport;
GO

SELECT 'bronze.usda_gats_raw'              AS tabla, COUNT(*) AS filas FROM bronze.usda_gats_raw              UNION ALL
SELECT 'bronze.cmo_prices_raw'             AS tabla, COUNT(*) AS filas FROM bronze.cmo_prices_raw             UNION ALL
SELECT 'bronze.faostat_items_raw'          AS tabla, COUNT(*) AS filas FROM bronze.faostat_items_raw          UNION ALL
SELECT 'bronze.faostat_country_groups_raw' AS tabla, COUNT(*) AS filas FROM bronze.faostat_country_groups_raw;
GO
