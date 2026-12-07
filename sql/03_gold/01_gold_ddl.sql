-- 01_gold_ddl.sql: Esquema Estrella puro (1 Hecho + 4 Dimensiones + 3 tablas ML - R4 y R6)
-- Grano de gold.fact_exportaciones: "Una fila por producto HS6, region destino, unidad de medida y mes (2021-2025)."
USE DW_AgroExport;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 1. Dimensiones del Esquema Estrella (todas con SK y miembro desconocido -1)
CREATE TABLE gold.dim_fecha (
    fecha_sk            INT          NOT NULL PRIMARY KEY, -- YYYYMMDD o -1
    fecha               DATE         NOT NULL UNIQUE,
    anio                SMALLINT     NOT NULL,
    trimestre           TINYINT      NOT NULL,
    mes                 TINYINT      NOT NULL,
    nombre_mes          NVARCHAR(20) NOT NULL,
    anio_mes            CHAR(7)      NOT NULL,
    estacion_eeuu       NVARCHAR(25) NOT NULL,
    es_cosecha_eeuu     BIT          NOT NULL
);

CREATE TABLE gold.dim_producto (
    producto_sk             INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    hs6_code                CHAR(6)           NOT NULL,
    nombre_producto         NVARCHAR(250)     NOT NULL,
    familia_producto        NVARCHAR(80)      NOT NULL,
    fao_item_code           NVARCHAR(20)      NOT NULL,
    fao_item_nombre         NVARCHAR(300)     NOT NULL,
    cpc_code                NVARCHAR(200)     NOT NULL,
    commodity_cmo_ref       NVARCHAR(80)      NOT NULL,
    -- Columnas SCD Tipo 2
    fecha_inicio_vigencia   DATE              NOT NULL,
    fecha_fin_vigencia      DATE              NULL,
    es_vigente              BIT               NOT NULL DEFAULT 1,
    hash_scd2               VARBINARY(32)     NOT NULL
);
CREATE UNIQUE NONCLUSTERED INDEX UX_dim_producto_vigente ON gold.dim_producto(hs6_code) WHERE es_vigente = 1;

CREATE TABLE gold.dim_region_destino (
    region_sk           INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    fao_group_code      NVARCHAR(20)      NOT NULL UNIQUE,
    nombre_region_fao   NVARCHAR(150)     NOT NULL,
    partner_usda        NVARCHAR(100)     NOT NULL,
    macro_continente    NVARCHAR(60)      NOT NULL,
    num_paises_iso      INT               NOT NULL
);

CREATE TABLE gold.dim_unidad_medida (
    uom_sk              INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    uom_codigo          NVARCHAR(20)      NOT NULL UNIQUE,
    descripcion_unidad  NVARCHAR(80)      NOT NULL,
    factor_mt           DECIMAL(18,6)     NULL
);

-- 2. Tabla de Hechos Central del Esquema Estrella
CREATE TABLE gold.fact_exportaciones (
    exportacion_id          BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    fecha_sk                INT           NOT NULL REFERENCES gold.dim_fecha(fecha_sk),
    producto_sk             INT           NOT NULL REFERENCES gold.dim_producto(producto_sk),
    region_sk               INT           NOT NULL REFERENCES gold.dim_region_destino(region_sk),
    uom_sk                  INT           NOT NULL REFERENCES gold.dim_unidad_medida(uom_sk),
    valor_miles_usd         DECIMAL(18,4) NOT NULL,
    valor_fob_usd           DECIMAL(18,2) NOT NULL,
    cantidad_origen         DECIMAL(18,4) NOT NULL,
    cantidad_mt             DECIMAL(18,4) NULL,
    precio_real_usd_mt      DECIMAL(18,4) NULL,
    precio_cmo_usd_mt       DECIMAL(18,4) NULL,
    diferencial_usd_mt      DECIMAL(18,4) NULL,
    bajo_mercado_flag       BIT           NULL,
    CONSTRAINT UQ_fact_exp_grano UNIQUE (fecha_sk, producto_sk, region_sk, uom_sk)
);
CREATE NONCLUSTERED INDEX IX_fact_fecha    ON gold.fact_exportaciones(fecha_sk)    INCLUDE (valor_fob_usd, cantidad_mt);
CREATE NONCLUSTERED INDEX IX_fact_producto ON gold.fact_exportaciones(producto_sk) INCLUDE (valor_fob_usd, cantidad_mt);
CREATE NONCLUSTERED INDEX IX_fact_region   ON gold.fact_exportaciones(region_sk)   INCLUDE (valor_fob_usd, cantidad_mt);

-- 3. Tablas de resultados de Mineria de Datos en Capa Oro (para Power BI - R6 y R7)
CREATE TABLE gold.pronostico_mensual (
    pronostico_id           INT IDENTITY(1,1) PRIMARY KEY,
    fecha_sk                INT           NOT NULL REFERENCES gold.dim_fecha(fecha_sk),
    fecha_mes               DATE          NOT NULL,
    modelo                  NVARCHAR(40)  NOT NULL,
    tipo_periodo            NVARCHAR(20)  NOT NULL, -- TRAIN, TEST, FUTURO
    valor_real_musd         DECIMAL(18,4) NULL,
    pronostico_musd         DECIMAL(18,4) NOT NULL,
    ic_inferior_95          DECIMAL(18,4) NULL,
    ic_superior_95          DECIMAL(18,4) NULL,
    rmse_prueba             DECIMAL(18,4) NULL,
    mape_prueba_pct         DECIMAL(18,4) NULL,
    es_modelo_ganador       BIT           NOT NULL DEFAULT 0,
    CONSTRAINT UQ_pronostico UNIQUE (fecha_sk, modelo)
);

CREATE TABLE gold.segmentacion_kmeans (
    segmentacion_id         INT IDENTITY(1,1) PRIMARY KEY,
    region_sk               INT           NOT NULL REFERENCES gold.dim_region_destino(region_sk),
    producto_sk             INT           NOT NULL REFERENCES gold.dim_producto(producto_sk),
    cluster_id              INT           NOT NULL,
    nombre_segmento         NVARCHAR(80)  NOT NULL,
    valor_total_musd        DECIMAL(18,4) NOT NULL,
    volumen_total_mt        DECIMAL(18,4) NOT NULL,
    precio_prom_usd_mt      DECIMAL(18,4) NOT NULL,
    meses_activos           INT           NOT NULL,
    pca_1                   DECIMAL(18,6) NOT NULL,
    pca_2                   DECIMAL(18,6) NOT NULL,
    silhouette_score        DECIMAL(18,4) NOT NULL,
    CONSTRAINT UQ_kmeans UNIQUE (region_sk, producto_sk)
);

CREATE TABLE gold.clasificacion_riesgo (
    clasificacion_id        INT IDENTITY(1,1) PRIMARY KEY,
    exportacion_id          BIGINT        NOT NULL UNIQUE REFERENCES gold.fact_exportaciones(exportacion_id),
    fecha_sk                INT           NOT NULL REFERENCES gold.dim_fecha(fecha_sk),
    region_sk               INT           NOT NULL REFERENCES gold.dim_region_destino(region_sk),
    producto_sk             INT           NOT NULL REFERENCES gold.dim_producto(producto_sk),
    particion               NVARCHAR(10)  NOT NULL,
    bajo_mercado_real       TINYINT       NOT NULL,
    bajo_mercado_pred       TINYINT       NOT NULL,
    probabilidad_riesgo     DECIMAL(18,4) NOT NULL,
    nivel_alerta            NVARCHAR(20)  NOT NULL,
    accuracy_test           DECIMAL(18,4) NOT NULL,
    f1_test                 DECIMAL(18,4) NOT NULL,
    roc_auc_test            DECIMAL(18,4) NOT NULL
);
GO
