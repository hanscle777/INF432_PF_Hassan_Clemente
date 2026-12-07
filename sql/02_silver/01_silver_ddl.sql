-- 01_silver_ddl.sql: 4 tablas limpias y tipadas (1 por cada tabla de Bronce - R3 / Plantilla 4.2)
USE DW_AgroExport;
GO

CREATE TABLE silver.faostat_items (
    hs6_code            CHAR(6)       NOT NULL PRIMARY KEY,
    fao_item_code       NVARCHAR(20)  NOT NULL,
    fao_item_name       NVARCHAR(300) NOT NULL,
    fao_domain_name     NVARCHAR(250) NOT NULL,
    cpc_code            NVARCHAR(200) NULL,
    dwh_create_date     DATETIME2     NOT NULL DEFAULT SYSDATETIME()
);

CREATE TABLE silver.faostat_regiones (
    country_group_code  NVARCHAR(20)  NOT NULL PRIMARY KEY,
    country_group_name  NVARCHAR(150) NOT NULL,
    group_m49_code      NVARCHAR(20)  NULL,
    macro_continente    NVARCHAR(60)  NOT NULL,
    num_paises_iso      INT           NOT NULL,
    dwh_create_date     DATETIME2     NOT NULL DEFAULT SYSDATETIME()
);

CREATE TABLE silver.cmo_precios (
    fecha_mes           DATE          NOT NULL,
    commodity_cmo       NVARCHAR(80)  NOT NULL,
    unidad_origen       NVARCHAR(20)  NOT NULL,
    precio_origen_usd   DECIMAL(18,4) NOT NULL,
    precio_usd_mt       DECIMAL(18,4) NOT NULL,
    dwh_create_date     DATETIME2     NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_silver_cmo PRIMARY KEY (fecha_mes, commodity_cmo)
);

CREATE TABLE silver.usda_exportaciones (
    fecha_mes               DATE          NOT NULL,
    anio                    SMALLINT      NOT NULL,
    mes                     TINYINT       NOT NULL,
    fao_group_code          NVARCHAR(20)  NOT NULL,
    region_fao_nombre       NVARCHAR(150) NOT NULL,
    partner_usda            NVARCHAR(100) NOT NULL,
    hs6_code                CHAR(6)       NOT NULL,
    producto_usda           NVARCHAR(250) NOT NULL,
    familia_producto        NVARCHAR(80)  NOT NULL,
    uom_codigo              NVARCHAR(20)  NOT NULL,
    valor_miles_usd         DECIMAL(18,4) NOT NULL,
    valor_fob_usd           DECIMAL(18,2) NOT NULL,
    cantidad_origen         DECIMAL(18,4) NOT NULL,
    cantidad_mt             DECIMAL(18,4) NULL,
    precio_real_usd_mt      DECIMAL(18,4) NULL,
    commodity_cmo_ref       NVARCHAR(80)  NULL,
    precio_cmo_usd_mt       DECIMAL(18,4) NULL,
    bajo_mercado_flag       BIT           NULL,
    dwh_create_date         DATETIME2     NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_silver_usda PRIMARY KEY (fecha_mes, region_fao_nombre, hs6_code, uom_codigo)
);
GO
