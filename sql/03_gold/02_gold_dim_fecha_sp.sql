-- 02_gold_dim_fecha_sp.sql: Genera gold.dim_fecha (2020-2027 + miembro -1) y diccionario de datos (R4)
USE DW_AgroExport;
GO

CREATE OR ALTER PROCEDURE gold.sp_generar_dim_fecha
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM gold.dim_fecha WHERE fecha_sk = -1)
        INSERT INTO gold.dim_fecha VALUES (-1, '1900-01-01', 1900, 0, 0, N'Desconocido', '1900-00', N'Desconocido', 0);

    ;WITH cal AS (
        SELECT CAST('2020-01-01' AS DATE) AS f
        UNION ALL
        SELECT DATEADD(DAY, 1, f) FROM cal WHERE f < '2027-12-31'
    )
    INSERT INTO gold.dim_fecha (fecha_sk, fecha, anio, trimestre, mes, nombre_mes, anio_mes, estacion_eeuu, es_cosecha_eeuu)
    SELECT
        YEAR(f)*10000 + MONTH(f)*100 + DAY(f), f, YEAR(f), DATEPART(QUARTER, f), MONTH(f),
        CHOOSE(MONTH(f), N'Enero',N'Febrero',N'Marzo',N'Abril',N'Mayo',N'Junio',N'Julio',N'Agosto',N'Septiembre',N'Octubre',N'Noviembre',N'Diciembre'),
        CONCAT(YEAR(f), '-', RIGHT('0' + CAST(MONTH(f) AS VARCHAR(2)), 2)),
        CASE WHEN MONTH(f) IN (3,4,5) THEN N'Primavera' WHEN MONTH(f) IN (6,7,8) THEN N'Verano'
             WHEN MONTH(f) IN (9,10,11) THEN N'Otoño (Cosecha)' ELSE N'Invierno' END,
        CASE WHEN MONTH(f) IN (9,10,11,12) THEN 1 ELSE 0 END
    FROM cal
    WHERE NOT EXISTS (SELECT 1 FROM gold.dim_fecha d WHERE d.fecha = cal.f)
    OPTION (MAXRECURSION 4000);

    TRUNCATE TABLE ctl.diccionario_datos_gold;
    INSERT INTO ctl.diccionario_datos_gold VALUES
        (N'gold.dim_fecha',          N'fecha_sk',           N'INT',           N'Clave sustituta de fecha (YYYYMMDD)',            N'Generada en Oro',                       N'PK; -1 = desconocido'),
        (N'gold.dim_producto',       N'producto_sk',        N'INT',           N'Clave sustituta de producto (SCD Tipo 2)',       N'IDENTITY',                              N'PK; -1 = desconocido'),
        (N'gold.dim_producto',       N'hs6_code',           N'CHAR(6)',       N'Codigo arancelario internacional de 6 digitos',  N'silver.usda_exportaciones.hs6_code',    N'Clave de negocio'),
        (N'gold.dim_producto',       N'fao_item_nombre',    N'NVARCHAR(300)', N'Nombre estandarizado FAOSTAT',                   N'silver.faostat_items.fao_item_name',    N'Dim. conformada USDA+FAO'),
        (N'gold.dim_region_destino', N'region_sk',          N'INT',           N'Clave sustituta de region destino (SCD Tipo 1)', N'IDENTITY',                              N'PK; -1 = desconocido'),
        (N'gold.dim_region_destino', N'fao_group_code',     N'NVARCHAR(20)',  N'Codigo oficial FAO de bloque geografico',        N'silver.faostat_regiones',               N'Clave de negocio'),
        (N'gold.dim_unidad_medida',  N'uom_sk',             N'INT',           N'Clave sustituta de unidad comercial',            N'IDENTITY',                              N'PK; -1 = desconocido'),
        (N'gold.fact_exportaciones', N'valor_fob_usd',      N'DECIMAL(18,2)', N'Facturacion FOB exportada en USD',               N'silver.usda_exportaciones',             N'valor_miles_usd * 1000'),
        (N'gold.fact_exportaciones', N'cantidad_mt',        N'DECIMAL(18,4)', N'Volumen fisico en toneladas metricas',           N'silver.usda_exportaciones',             N'MT directo; KG / 1000'),
        (N'gold.fact_exportaciones', N'precio_cmo_usd_mt',  N'DECIMAL(18,4)', N'Precio internacional Banco Mundial (USD/MT)',    N'silver.cmo_precios.precio_usd_mt',      N'Referencia de mercado'),
        (N'gold.fact_exportaciones', N'bajo_mercado_flag',  N'BIT',           N'1 si precio_real_usd_mt < precio_cmo_usd_mt',    N'silver.usda_exportaciones',             N'Target Decision 3');
END;
GO
