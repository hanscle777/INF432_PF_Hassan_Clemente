-- 03_gold_load_sp.sql: Carga re-ejecutable (idempotente) del Esquema Estrella (R4)
USE DW_AgroExport;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE gold.sp_cargar_gold
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t0 DATETIME2 = SYSDATETIME(), @lote_id INT;
    DECLARE @leidas INT, @cargadas INT, @s_orig DECIMAL(18,2), @s_dest DECIMAL(18,2);

    INSERT INTO ctl.etl_lote_log (capa, procedimiento, estado, mensaje)
    VALUES (N'GOLD', N'gold.sp_cargar_gold', N'EN_PROCESO', N'Carga idempotente Plata -> Oro');
    SET @lote_id = SCOPE_IDENTITY();

    BEGIN TRY
        EXEC gold.sp_generar_dim_fecha;

        -- 1. Miembro desconocido (-1) en dimensiones IDENTITY
        IF NOT EXISTS (SELECT 1 FROM gold.dim_producto WHERE producto_sk = -1)
        BEGIN
            SET IDENTITY_INSERT gold.dim_producto ON;
            INSERT INTO gold.dim_producto (producto_sk, hs6_code, nombre_producto, familia_producto, fao_item_code, fao_item_nombre, cpc_code, commodity_cmo_ref, fecha_inicio_vigencia, es_vigente, hash_scd2)
            VALUES (-1, '000000', N'Desconocido', N'Sin Clasificar', N'-1', N'Desconocido', N'N/D', N'Sin Referencia', '1900-01-01', 1, HASHBYTES('SHA2_256', N'-1'));
            SET IDENTITY_INSERT gold.dim_producto OFF;
        END;

        IF NOT EXISTS (SELECT 1 FROM gold.dim_region_destino WHERE region_sk = -1)
        BEGIN
            SET IDENTITY_INSERT gold.dim_region_destino ON;
            INSERT INTO gold.dim_region_destino (region_sk, fao_group_code, nombre_region_fao, partner_usda, macro_continente, num_paises_iso)
            VALUES (-1, N'-1', N'Desconocido', N'Desconocido', N'Desconocido', 0);
            SET IDENTITY_INSERT gold.dim_region_destino OFF;
        END;

        IF NOT EXISTS (SELECT 1 FROM gold.dim_unidad_medida WHERE uom_sk = -1)
        BEGIN
            SET IDENTITY_INSERT gold.dim_unidad_medida ON;
            INSERT INTO gold.dim_unidad_medida (uom_sk, uom_codigo, descripcion_unidad, factor_mt)
            VALUES (-1, N'N/D', N'Desconocida', NULL);
            SET IDENTITY_INSERT gold.dim_unidad_medida OFF;
        END;

        -- 2. Dimension Producto (Conformada USDA + FAOSTAT + CMO) con SCD Tipo 2
        IF OBJECT_ID('tempdb..#stg_prod') IS NOT NULL DROP TABLE #stg_prod;
        SELECT
            u.hs6_code,
            MAX(u.producto_usda)                            AS nombre_producto,
            MAX(u.familia_producto)                         AS familia_producto,
            ISNULL(f.fao_item_code, N'-1')                  AS fao_item_code,
            ISNULL(f.fao_item_name, N'No Clasificado FAO')  AS fao_item_nombre,
            ISNULL(f.cpc_code, N'N/D')                      AS cpc_code,
            ISNULL(MAX(u.commodity_cmo_ref), N'Sin Referencia') AS commodity_cmo_ref,
            HASHBYTES('SHA2_256', CONCAT_WS(N'|', MAX(u.producto_usda), MAX(u.familia_producto), ISNULL(f.fao_item_name, N''), ISNULL(MAX(u.commodity_cmo_ref), N''))) AS hash_scd2
        INTO #stg_prod
        FROM silver.usda_exportaciones u
        LEFT JOIN silver.faostat_items f ON u.hs6_code = f.hs6_code
        GROUP BY u.hs6_code, f.fao_item_code, f.fao_item_name, f.cpc_code;

        UPDATE dp SET dp.es_vigente = 0, dp.fecha_fin_vigencia = CAST(SYSDATETIME() AS DATE)
        FROM gold.dim_producto dp
        INNER JOIN #stg_prod s ON dp.hs6_code = s.hs6_code
        WHERE dp.es_vigente = 1 AND dp.hash_scd2 <> s.hash_scd2;

        INSERT INTO gold.dim_producto (hs6_code, nombre_producto, familia_producto, fao_item_code, fao_item_nombre, cpc_code, commodity_cmo_ref, fecha_inicio_vigencia, es_vigente, hash_scd2)
        SELECT s.hs6_code, s.nombre_producto, s.familia_producto, s.fao_item_code, s.fao_item_nombre, s.cpc_code, s.commodity_cmo_ref, '2021-01-01', 1, s.hash_scd2
        FROM #stg_prod s
        WHERE NOT EXISTS (SELECT 1 FROM gold.dim_producto dp WHERE dp.hs6_code = s.hs6_code AND dp.es_vigente = 1);

        -- 3. Dimension Region Destino y Unidad de Medida (SCD Tipo 1 con MERGE)
        MERGE gold.dim_region_destino AS tgt
        USING (
            SELECT DISTINCT r.country_group_code, r.country_group_name, u.partner_usda, r.macro_continente, r.num_paises_iso
            FROM silver.faostat_regiones r
            INNER JOIN silver.usda_exportaciones u ON r.country_group_code = u.fao_group_code
        ) AS src ON tgt.fao_group_code = src.country_group_code
        WHEN MATCHED THEN UPDATE SET tgt.nombre_region_fao = src.country_group_name, tgt.partner_usda = src.partner_usda, tgt.macro_continente = src.macro_continente, tgt.num_paises_iso = src.num_paises_iso
        WHEN NOT MATCHED THEN INSERT (fao_group_code, nombre_region_fao, partner_usda, macro_continente, num_paises_iso)
        VALUES (src.country_group_code, src.country_group_name, src.partner_usda, src.macro_continente, src.num_paises_iso);

        MERGE gold.dim_unidad_medida AS tgt
        USING (
            SELECT DISTINCT uom_codigo,
                CASE uom_codigo WHEN N'MT' THEN N'Toneladas Métricas' WHEN N'KG' THEN N'Kilogramos' WHEN N'KL' THEN N'Kilolitros' ELSE N'Unidades / Otros' END AS desc_u,
                CASE uom_codigo WHEN N'MT' THEN 1.0 WHEN N'KG' THEN 0.001 END AS factor_mt
            FROM silver.usda_exportaciones
        ) AS src ON tgt.uom_codigo = src.uom_codigo
        WHEN MATCHED THEN UPDATE SET tgt.descripcion_unidad = src.desc_u, tgt.factor_mt = src.factor_mt
        WHEN NOT MATCHED THEN INSERT (uom_codigo, descripcion_unidad, factor_mt) VALUES (src.uom_codigo, src.desc_u, src.factor_mt);

        UPDATE STATISTICS gold.dim_fecha;
        UPDATE STATISTICS gold.dim_producto;
        UPDATE STATISTICS gold.dim_region_destino;
        UPDATE STATISTICS gold.dim_unidad_medida;

        -- 4. Tabla de Hechos gold.fact_exportaciones (idempotente con MERGE)
        SELECT @leidas = COUNT(*), @s_orig = SUM(valor_miles_usd) FROM silver.usda_exportaciones;

        MERGE gold.fact_exportaciones AS tgt
        USING (
            SELECT
                ISNULL(df.fecha_sk, -1) AS fecha_sk,
                ISNULL(dp.producto_sk, -1) AS producto_sk,
                ISNULL(dr.region_sk, -1) AS region_sk,
                ISNULL(du.uom_sk, -1) AS uom_sk,
                s.valor_miles_usd, s.valor_fob_usd, s.cantidad_origen, s.cantidad_mt,
                s.precio_real_usd_mt, s.precio_cmo_usd_mt,
                s.precio_real_usd_mt - s.precio_cmo_usd_mt AS diferencial_usd_mt,
                s.bajo_mercado_flag
            FROM silver.usda_exportaciones s
            LEFT JOIN gold.dim_fecha df          ON df.fecha = s.fecha_mes
            LEFT JOIN gold.dim_producto dp       ON dp.hs6_code = s.hs6_code AND dp.es_vigente = 1
            LEFT JOIN gold.dim_region_destino dr ON dr.fao_group_code = s.fao_group_code
            LEFT JOIN gold.dim_unidad_medida du  ON du.uom_codigo = s.uom_codigo
        ) AS src
        ON tgt.fecha_sk = src.fecha_sk AND tgt.producto_sk = src.producto_sk AND tgt.region_sk = src.region_sk AND tgt.uom_sk = src.uom_sk
        WHEN MATCHED THEN UPDATE SET
            tgt.valor_miles_usd = src.valor_miles_usd, tgt.valor_fob_usd = src.valor_fob_usd,
            tgt.cantidad_origen = src.cantidad_origen, tgt.cantidad_mt = src.cantidad_mt,
            tgt.precio_real_usd_mt = src.precio_real_usd_mt, tgt.precio_cmo_usd_mt = src.precio_cmo_usd_mt,
            tgt.diferencial_usd_mt = src.diferencial_usd_mt, tgt.bajo_mercado_flag = src.bajo_mercado_flag
        WHEN NOT MATCHED THEN INSERT (
            fecha_sk, producto_sk, region_sk, uom_sk, valor_miles_usd, valor_fob_usd,
            cantidad_origen, cantidad_mt, precio_real_usd_mt, precio_cmo_usd_mt, diferencial_usd_mt, bajo_mercado_flag
        ) VALUES (
            src.fecha_sk, src.producto_sk, src.region_sk, src.uom_sk, src.valor_miles_usd, src.valor_fob_usd,
            src.cantidad_origen, src.cantidad_mt, src.precio_real_usd_mt, src.precio_cmo_usd_mt, src.diferencial_usd_mt, src.bajo_mercado_flag
        );

        SELECT @cargadas = COUNT(*), @s_dest = SUM(valor_miles_usd) FROM gold.fact_exportaciones;
        INSERT INTO ctl.cifras_control (lote_id, capa, proceso, filas_leidas, filas_rechazadas, filas_cargadas, suma_origen, suma_destino, diferencia_suma)
        VALUES (@lote_id, N'GOLD', N'Plata -> Oro (gold.fact_exportaciones)', @leidas, 0, @cargadas, @s_orig, @s_dest, @s_orig - @s_dest);

        UPDATE ctl.etl_lote_log
        SET fecha_fin = SYSDATETIME(), duracion_ms = DATEDIFF(MILLISECOND, @t0, SYSDATETIME()),
            estado = N'COMPLETADO', mensaje = N'Esquema Estrella cargado sin duplicados'
        WHERE lote_id = @lote_id;
    END TRY
    BEGIN CATCH
        UPDATE ctl.etl_lote_log SET fecha_fin = SYSDATETIME(), estado = N'ERROR', mensaje = ERROR_MESSAGE() WHERE lote_id = @lote_id;
        THROW;
    END CATCH
END;
GO

EXEC gold.sp_cargar_gold;
GO
