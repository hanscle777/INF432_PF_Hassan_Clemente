-- 02_bronze_load_sp.sql: Carga cruda de las 4 fuentes mediante BULK INSERT (R2)
USE DW_AgroExport;
GO

CREATE OR ALTER PROCEDURE bronze.sp_cargar_bronze
    @ruta NVARCHAR(500) = N'D:\Soporte para la toma de decisiones\PROYECTO_FINAL\'
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t0 DATETIME2 = SYSDATETIME(), @lote_id INT, @n INT, @sql NVARCHAR(MAX);

    INSERT INTO ctl.etl_lote_log (capa, procedimiento, estado, mensaje)
    VALUES (N'BRONZE', N'bronze.sp_cargar_bronze', N'EN_PROCESO', N'Ingesta cruda 4 fuentes');
    SET @lote_id = SCOPE_IDENTITY();

    BEGIN TRY
        -- 1. USDA Exportaciones
        TRUNCATE TABLE bronze.usda_gats_raw;
        SET @sql = N'BULK INSERT bronze.usda_gats_raw FROM ''' + @ruta + N'data\processed\gats_publish_raw.csv'' WITH (FORMAT=''CSV'', FIRSTROW=1, CODEPAGE=''65001'', ROWTERMINATOR=''0x0d0a'', TABLOCK);';
        EXEC sp_executesql @sql;
        SELECT @n = COUNT(*) FROM bronze.usda_gats_raw;
        INSERT INTO ctl.cifras_control (lote_id, capa, proceso, filas_leidas, filas_cargadas) VALUES (@lote_id, N'BRONZE', N'Ingesta USDA GATS', @n, @n);

        -- 2. Banco Mundial CMO Precios
        TRUNCATE TABLE bronze.cmo_prices_raw;
        SET @sql = N'BULK INSERT bronze.cmo_prices_raw FROM ''' + @ruta + N'data\processed\cmo_monthly_prices_raw.csv'' WITH (FORMAT=''CSV'', FIRSTROW=1, CODEPAGE=''65001'', ROWTERMINATOR=''0x0d0a'', TABLOCK);';
        EXEC sp_executesql @sql;
        SELECT @n = COUNT(*) FROM bronze.cmo_prices_raw;
        INSERT INTO ctl.cifras_control (lote_id, capa, proceso, filas_leidas, filas_cargadas) VALUES (@lote_id, N'BRONZE', N'Ingesta CMO Precios', @n, @n);

        -- 3. FAOSTAT Items
        TRUNCATE TABLE bronze.faostat_items_raw;
        SET @sql = N'BULK INSERT bronze.faostat_items_raw FROM ''' + @ruta + N'data\raw\FAOSTAT_data_12-2-2026.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'', ROWTERMINATOR=''0x0d0a'', TABLOCK);';
        EXEC sp_executesql @sql;
        SELECT @n = COUNT(*) FROM bronze.faostat_items_raw;
        INSERT INTO ctl.cifras_control (lote_id, capa, proceso, filas_leidas, filas_cargadas) VALUES (@lote_id, N'BRONZE', N'Ingesta FAOSTAT Items', @n, @n);

        -- 4. FAOSTAT Country Groups
        TRUNCATE TABLE bronze.faostat_country_groups_raw;
        SET @sql = N'BULK INSERT bronze.faostat_country_groups_raw FROM ''' + @ruta + N'data\raw\FAOSTAT_data_12-2-2026 country group.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'', ROWTERMINATOR=''0x0d0a'', TABLOCK);';
        EXEC sp_executesql @sql;
        SELECT @n = COUNT(*) FROM bronze.faostat_country_groups_raw;
        INSERT INTO ctl.cifras_control (lote_id, capa, proceso, filas_leidas, filas_cargadas) VALUES (@lote_id, N'BRONZE', N'Ingesta FAOSTAT Regiones', @n, @n);

        UPDATE ctl.etl_lote_log
        SET fecha_fin = SYSDATETIME(), duracion_ms = DATEDIFF(MILLISECOND, @t0, SYSDATETIME()),
            estado = N'COMPLETADO', mensaje = N'4 fuentes cargadas en Bronce sin cambios'
        WHERE lote_id = @lote_id;
    END TRY
    BEGIN CATCH
        UPDATE ctl.etl_lote_log SET fecha_fin = SYSDATETIME(), estado = N'ERROR', mensaje = ERROR_MESSAGE() WHERE lote_id = @lote_id;
        THROW;
    END CATCH
END;
GO

EXEC bronze.sp_cargar_bronze;
GO
