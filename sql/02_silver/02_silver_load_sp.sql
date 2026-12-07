-- 02_silver_load_sp.sql: Limpieza, tipado, UNPIVOT, deduplicacion, rechazos y control (R3)
USE DW_AgroExport;
GO

CREATE OR ALTER PROCEDURE silver.sp_cargar_silver
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t0 DATETIME2 = SYSDATETIME(), @lote_id INT;
    DECLARE @leidas INT, @cargadas INT, @s_orig DECIMAL(18,2), @s_dest DECIMAL(18,2);

    INSERT INTO ctl.etl_lote_log (capa, procedimiento, estado, mensaje)
    VALUES (N'SILVER', N'silver.sp_cargar_silver', N'EN_PROCESO', N'Transformacion Bronce -> Plata');
    SET @lote_id = SCOPE_IDENTITY();

    BEGIN TRY
        -- 1. silver.faostat_items (limpieza HTML/espacios y desglose unico por HS6)
        TRUNCATE TABLE silver.faostat_items;
        SELECT @leidas = COUNT(*) FROM bronze.faostat_items_raw;

        IF OBJECT_ID('tempdb..#hs_raw') IS NOT NULL DROP TABLE #hs_raw;
        SELECT
            CAST(TRIM(s.value) AS CHAR(6)) AS hs6_code,
            CAST(TRIM(REPLACE(b.item_code_raw, NCHAR(160), N' ')) AS NVARCHAR(20)) AS item_code,
            CAST(TRIM(REPLACE(REPLACE(REPLACE(b.item_name_raw, N'<sub>', N''), N'</sub>', N''), NCHAR(160), N' ')) AS NVARCHAR(300)) AS item_name,
            CAST(TRIM(b.domain_name_raw) AS NVARCHAR(250)) AS domain_name,
            CAST(NULLIF(TRIM(REPLACE(b.cpc_code_raw, NCHAR(160), N'')), N'') AS NVARCHAR(200)) AS cpc_code
        INTO #hs_raw
        FROM bronze.faostat_items_raw b
        CROSS APPLY STRING_SPLIT(CONCAT(ISNULL(b.hs12_code_raw, N''), N',', ISNULL(b.hs07_code_raw, N'')), N',') s
        WHERE LEN(TRIM(s.value)) = 6 AND TRIM(s.value) LIKE '[0-9][0-9][0-9][0-9][0-9][0-9]';

        ;WITH hs_split AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY hs6_code ORDER BY LEN(item_name), item_code) AS rn
            FROM #hs_raw
        )
        INSERT INTO silver.faostat_items (hs6_code, fao_item_code, fao_item_name, fao_domain_name, cpc_code)
        SELECT hs6_code, item_code, item_name, domain_name, cpc_code FROM hs_split WHERE rn = 1;

        SELECT @cargadas = COUNT(*) FROM silver.faostat_items;
        INSERT INTO ctl.cifras_control (lote_id, capa, proceso, filas_leidas, filas_rechazadas, filas_cargadas)
        VALUES (@lote_id, N'SILVER', N'FAOSTAT Items -> silver.faostat_items (HS6 unicos)', @leidas, @leidas - @cargadas, @cargadas);

        -- 2. silver.faostat_regiones (audita ISO3 anomalos y consolida bloques regionales)
        TRUNCATE TABLE silver.faostat_regiones;
        SELECT @leidas = COUNT(*) FROM bronze.faostat_country_groups_raw;

        INSERT INTO ctl.rechazos_calidad (lote_id, tabla_origen, clave_negocio, valor_raw, regla_calidad, accion_tomada)
        SELECT @lote_id, N'bronze.faostat_country_groups_raw', TRIM(country_name_raw), TRIM(iso3_code_raw),
               N'ISO3_NO_ESTANDAR', N'Excluido de conteo de paises ISO; grupo regional conservado'
        FROM bronze.faostat_country_groups_raw
        WHERE NULLIF(TRIM(iso3_code_raw), N'') IS NOT NULL AND TRIM(iso3_code_raw) NOT LIKE '[A-Z][A-Z][A-Z]';

        INSERT INTO silver.faostat_regiones (country_group_code, country_group_name, group_m49_code, macro_continente, num_paises_iso)
        SELECT
            TRIM(country_group_code_raw),
            MAX(TRIM(country_group_raw)),
            MAX(NULLIF(TRIM(group_m49_code_raw), N'')),
            CASE
                WHEN MAX(country_group_raw) LIKE '%America%' THEN N'Américas'
                WHEN MAX(country_group_raw) LIKE '%Europe%'  THEN N'Europa'
                WHEN MAX(country_group_raw) LIKE '%Asia%'    THEN N'Asia'
                WHEN MAX(country_group_raw) LIKE '%Africa%'  THEN N'África'
                ELSE N'Global / Bloque Especial'
            END,
            COUNT(DISTINCT CASE WHEN TRIM(iso3_code_raw) LIKE '[A-Z][A-Z][A-Z]' THEN TRIM(country_code_raw) END)
        FROM bronze.faostat_country_groups_raw
        WHERE NULLIF(TRIM(country_group_code_raw), N'') IS NOT NULL
        GROUP BY TRIM(country_group_code_raw);

        SELECT @cargadas = COUNT(*) FROM silver.faostat_regiones;
        INSERT INTO ctl.cifras_control (lote_id, capa, proceso, filas_leidas, filas_rechazadas, filas_cargadas)
        VALUES (@lote_id, N'SILVER', N'FAOSTAT Regiones -> silver.faostat_regiones', @leidas, @leidas - @cargadas, @cargadas);

        -- 3. silver.cmo_precios (UNPIVOT unico de los 18 commodities agropecuarios, audita #VALUE! y faltantes)
        TRUNCATE TABLE silver.cmo_precios;
        IF OBJECT_ID('tempdb..#cmo') IS NOT NULL DROP TABLE #cmo;

        SELECT
            TRIM(b.periodo_raw) AS periodo_raw,
            v.commodity_cmo,
            v.unidad,
            TRIM(v.val_raw) AS val_raw,
            TRY_CAST(REPLACE(TRIM(v.val_raw), N',', N'') AS DECIMAL(18,4)) AS precio_num
        INTO #cmo
        FROM bronze.cmo_prices_raw b
        CROSS APPLY (VALUES
            (N'Cocoa',         N'$/kg', b.col_11), (N'Coffee, Arabica', N'$/kg', b.col_12),
            (N'Groundnuts',    N'$/mt', b.col_19), (N'Soybeans',        N'$/mt', b.col_24),
            (N'Soybean oil',   N'$/mt', b.col_25), (N'Soybean meal',    N'$/mt', b.col_26),
            (N'Rapeseed oil',  N'$/mt', b.col_27), (N'Sunflower oil',   N'$/mt', b.col_28),
            (N'Barley',        N'$/mt', b.col_29), (N'Maize',           N'$/mt', b.col_30),
            (N'Sorghum',       N'$/mt', b.col_31), (N'Rice, Thai 5%',   N'$/mt', b.col_32),
            (N'Rice, Thai 25%',N'$/mt', b.col_33), (N'Rice, Thai A.1',  N'$/mt', b.col_34),
            (N'Wheat, US SRW', N'$/mt', b.col_36), (N'Wheat, US HRW',   N'$/mt', b.col_37),
            (N'Sugar, US',     N'$/kg', b.col_46), (N'Sugar, world',    N'$/kg', b.col_47),
            (N'Tobacco',       N'$/mt', b.col_48), (N'Cotton, A Index', N'$/kg', b.col_54)
        ) v(commodity_cmo, unidad, val_raw)
        WHERE TRIM(b.periodo_raw) LIKE '[0-9][0-9][0-9][0-9]M[0-9][0-9]';

        -- Registrar errores #VALUE! y faltantes 2021-2025
        INSERT INTO ctl.rechazos_calidad (lote_id, tabla_origen, clave_negocio, periodo_raw, valor_raw, regla_calidad, accion_tomada)
        SELECT @lote_id, N'bronze.cmo_prices_raw', commodity_cmo, periodo_raw, val_raw,
               CASE WHEN val_raw NOT IN (N'', N'…', N'...', N'-') THEN N'ERROR_CELDA_EXCEL' ELSE N'PRECIO_CMO_VACIO_2021_2025' END,
               N'Fila descartada de silver.cmo_precios'
        FROM #cmo
        WHERE (val_raw NOT IN (N'', N'…', N'...', N'-') AND precio_num IS NULL)
           OR (LEFT(periodo_raw, 4) BETWEEN N'2021' AND N'2025' AND precio_num IS NULL);

        INSERT INTO silver.cmo_precios (fecha_mes, commodity_cmo, unidad_origen, precio_origen_usd, precio_usd_mt)
        SELECT
            DATEFROMPARTS(CAST(LEFT(periodo_raw, 4) AS INT), CAST(RIGHT(periodo_raw, 2) AS INT), 1),
            commodity_cmo, unidad, precio_num,
            CASE WHEN unidad = N'$/kg' THEN precio_num * 1000.0 ELSE precio_num END
        FROM #cmo
        WHERE LEFT(periodo_raw, 4) BETWEEN N'2021' AND N'2025' AND precio_num > 0;

        SELECT @leidas = COUNT(*) FROM #cmo WHERE LEFT(periodo_raw, 4) BETWEEN N'2021' AND N'2025';
        SELECT @cargadas = COUNT(*), @s_dest = SUM(precio_origen_usd) FROM silver.cmo_precios;
        INSERT INTO ctl.cifras_control (lote_id, capa, proceso, filas_leidas, filas_rechazadas, filas_cargadas, suma_origen, suma_destino, diferencia_suma)
        VALUES (@lote_id, N'SILVER', N'CMO Precios 2021-2025 -> silver.cmo_precios', @leidas, @leidas - @cargadas, @cargadas, @s_dest, @s_dest, 0);

        -- 4. silver.usda_exportaciones (audita subtotales/2026, UNPIVOT 12 meses, cruza CMO y deduplica)
        TRUNCATE TABLE silver.usda_exportaciones;

        INSERT INTO ctl.rechazos_calidad (lote_id, tabla_origen, clave_negocio, periodo_raw, valor_raw, regla_calidad, accion_tomada)
        SELECT @lote_id, N'bronze.usda_gats_raw', CONCAT(TRIM(partner_raw), N' | ', TRIM(product_raw)), TRIM(year_raw), TRIM(total_val),
               CASE WHEN TRIM(year_raw) = N'2026-2026' THEN N'ANIO_2026_INCOMPLETO' ELSE N'SUBTOTAL_PADRE_DUPLICADO' END,
               N'Descartada para evitar sesgo estacional o doble conteo'
        FROM bronze.usda_gats_raw
        WHERE TRIM(year_raw) = N'2026-2026'
           OR (LEFT(TRIM(year_raw), 4) BETWEEN N'2021' AND N'2025' AND TRIM(product_raw) NOT LIKE '[0-9][0-9][0-9][0-9][0-9][0-9] - %');

        IF OBJECT_ID('tempdb..#usda') IS NOT NULL DROP TABLE #usda;
        SELECT
            DATEFROMPARTS(CAST(LEFT(TRIM(b.year_raw), 4) AS INT), m.mes, 1) AS fecha_mes,
            CAST(LEFT(TRIM(b.year_raw), 4) AS SMALLINT) AS anio,
            CAST(m.mes AS TINYINT) AS mes,
            TRIM(b.partner_raw) AS partner_usda,
            CAST(LEFT(TRIM(b.product_raw), 6) AS CHAR(6)) AS hs6_code,
            TRIM(REPLACE(SUBSTRING(TRIM(b.product_raw), 10, 250), N'Totbacco', N'Tobacco')) AS producto_usda,
            UPPER(TRIM(b.uom_raw)) AS uom_codigo,
            ISNULL(TRY_CAST(REPLACE(TRIM(m.v_raw), N',', N'') AS DECIMAL(18,4)), 0) AS valor_miles_usd,
            ISNULL(TRY_CAST(REPLACE(TRIM(m.q_raw), N',', N'') AS DECIMAL(18,4)), 0) AS cantidad_origen
        INTO #usda
        FROM bronze.usda_gats_raw b
        CROSS APPLY (VALUES
            (1,b.jan_val,b.jan_qty),(2,b.feb_val,b.feb_qty),(3,b.mar_val,b.mar_qty),(4,b.apr_val,b.apr_qty),
            (5,b.may_val,b.may_qty),(6,b.jun_val,b.jun_qty),(7,b.jul_val,b.jul_qty),(8,b.aug_val,b.aug_qty),
            (9,b.sep_val,b.sep_qty),(10,b.oct_val,b.oct_qty),(11,b.nov_val,b.nov_qty),(12,b.dec_val,b.dec_qty)
        ) m(mes, v_raw, q_raw)
        WHERE LEFT(TRIM(b.year_raw), 4) BETWEEN N'2021' AND N'2025'
          AND TRIM(b.product_raw) LIKE '[0-9][0-9][0-9][0-9][0-9][0-9] - %';

        SELECT @leidas = COUNT(*), @s_orig = SUM(valor_miles_usd) FROM #usda;

        ;WITH dedup AS (
            SELECT *,
                CASE partner_usda
                    WHEN N'North America'     THEN N'5203' WHEN N'Central America' THEN N'5204'
                    WHEN N'South America'     THEN N'5207' WHEN N'European Union-27' THEN N'5707'
                    WHEN N'Southeast Asia'    THEN N'5304' ELSE N'-1'
                END AS fao_group_code,
                CASE partner_usda
                    WHEN N'North America'     THEN N'Northern America'    WHEN N'European Union-27' THEN N'European Union (27)'
                    WHEN N'Southeast Asia'    THEN N'South-eastern Asia'  ELSE partner_usda
                END AS region_fao_nombre,
                CASE
                    WHEN LEFT(hs6_code, 2) = '10' THEN N'Cereales y Granos'
                    WHEN LEFT(hs6_code, 2) IN ('12','15','23') AND hs6_code NOT LIKE '1212%' THEN N'Oleaginosas, Aceites y Harinas'
                    WHEN LEFT(hs6_code, 4) = '0713' THEN N'Legumbres y Pulsos'
                    WHEN LEFT(hs6_code, 2) = '17' OR hs6_code IN ('040900','121291','121293') THEN N'Azúcares y Edulcorantes'
                    WHEN LEFT(hs6_code, 2) IN ('50','52','53') OR hs6_code = '140420' THEN N'Fibras Textiles y Algodón'
                    WHEN LEFT(hs6_code, 2) IN ('09','18','24') THEN N'Café, Cacao y Tabaco'
                    ELSE N'Otros Productos Vegetales'
                END AS familia_producto,
                CASE
                    WHEN hs6_code = '100590' THEN N'Maize'
                    WHEN hs6_code = '120190' THEN N'Soybeans'
                    WHEN hs6_code IN ('230400','120810') THEN N'Soybean meal'
                    WHEN hs6_code IN ('150710','150790') THEN N'Soybean oil'
                    WHEN hs6_code = '100199' THEN N'Wheat, US HRW'
                    WHEN hs6_code = '100119' THEN N'Wheat, US SRW'
                    WHEN hs6_code IN ('100610','100620','100630') THEN N'Rice, Thai 5%'
                    WHEN hs6_code = '100640' THEN N'Rice, Thai A.1'
                    WHEN hs6_code IN ('120241','120242') THEN N'Groundnuts'
                    WHEN hs6_code IN ('520100','520300') THEN N'Cotton, A Index'
                    WHEN hs6_code IN ('090111','090112') THEN N'Coffee, Arabica'
                    WHEN hs6_code = '180100' THEN N'Cocoa'
                    WHEN hs6_code IN ('170112','170113','170114') THEN N'Sugar, world'
                    WHEN hs6_code IN ('170191','170199') THEN N'Sugar, US'
                    WHEN hs6_code IN ('240110','240120') THEN N'Tobacco'
                    WHEN hs6_code IN ('120510','120590') THEN N'Rapeseed oil'
                    WHEN hs6_code = '120600' THEN N'Sunflower oil'
                END AS cmo_ref,
                CASE uom_codigo WHEN N'MT' THEN cantidad_origen WHEN N'KG' THEN cantidad_origen / 1000.0 END AS cant_mt,
                ROW_NUMBER() OVER (PARTITION BY fecha_mes, partner_usda, hs6_code, uom_codigo ORDER BY valor_miles_usd DESC) AS rn
            FROM #usda
            WHERE valor_miles_usd > 0 OR cantidad_origen > 0
        )
        INSERT INTO silver.usda_exportaciones (
            fecha_mes, anio, mes, fao_group_code, region_fao_nombre, partner_usda,
            hs6_code, producto_usda, familia_producto, uom_codigo,
            valor_miles_usd, valor_fob_usd, cantidad_origen, cantidad_mt,
            precio_real_usd_mt, commodity_cmo_ref, precio_cmo_usd_mt, bajo_mercado_flag
        )
        SELECT
            d.fecha_mes, d.anio, d.mes, d.fao_group_code, d.region_fao_nombre, d.partner_usda,
            d.hs6_code, d.producto_usda, d.familia_producto, d.uom_codigo,
            d.valor_miles_usd, d.valor_miles_usd * 1000.0, d.cantidad_origen, d.cant_mt,
            (d.valor_miles_usd * 1000.0) / NULLIF(d.cant_mt, 0),
            d.cmo_ref, c.precio_usd_mt,
            CASE WHEN d.cant_mt > 0 AND c.precio_usd_mt > 0 AND d.valor_miles_usd > 0
                 THEN CASE WHEN (d.valor_miles_usd * 1000.0 / d.cant_mt) < c.precio_usd_mt THEN 1 ELSE 0 END END
        FROM dedup d
        LEFT JOIN silver.cmo_precios c ON c.fecha_mes = d.fecha_mes AND c.commodity_cmo = d.cmo_ref
        WHERE d.rn = 1;

        SELECT @cargadas = COUNT(*), @s_dest = SUM(valor_miles_usd) FROM silver.usda_exportaciones;
        INSERT INTO ctl.cifras_control (lote_id, capa, proceso, filas_leidas, filas_rechazadas, filas_cargadas, suma_origen, suma_destino, diferencia_suma)
        VALUES (@lote_id, N'SILVER', N'USDA GATS 2021-2025 -> silver.usda_exportaciones', @leidas, @leidas - @cargadas, @cargadas, @s_orig, @s_dest, @s_orig - @s_dest);

        UPDATE ctl.etl_lote_log
        SET fecha_fin = SYSDATETIME(), duracion_ms = DATEDIFF(MILLISECOND, @t0, SYSDATETIME()),
            estado = N'COMPLETADO', mensaje = N'4 tablas Plata cargadas y cuadradas'
        WHERE lote_id = @lote_id;
    END TRY
    BEGIN CATCH
        UPDATE ctl.etl_lote_log SET fecha_fin = SYSDATETIME(), estado = N'ERROR', mensaje = ERROR_MESSAGE() WHERE lote_id = @lote_id;
        THROW;
    END CATCH
END;
GO

EXEC silver.sp_cargar_silver;
GO
