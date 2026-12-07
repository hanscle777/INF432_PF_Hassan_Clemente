-- 02_tablas_control.sql: Bitacora de lotes, cifras de control, rechazos y diccionario (R2, R3, R4)
USE DW_AgroExport;
GO

CREATE TABLE ctl.etl_lote_log (
    lote_id         INT IDENTITY(1,1) PRIMARY KEY,
    capa            NVARCHAR(20)  NOT NULL,
    procedimiento   NVARCHAR(100) NOT NULL,
    fecha_inicio    DATETIME2     NOT NULL DEFAULT SYSDATETIME(),
    fecha_fin       DATETIME2     NULL,
    duracion_ms     INT           NULL,
    estado          NVARCHAR(20)  NOT NULL,
    mensaje         NVARCHAR(300) NULL
);

CREATE TABLE ctl.cifras_control (
    control_id          INT IDENTITY(1,1) PRIMARY KEY,
    lote_id             INT           NOT NULL REFERENCES ctl.etl_lote_log(lote_id),
    capa                NVARCHAR(20)  NOT NULL,
    proceso             NVARCHAR(100) NOT NULL,
    filas_leidas        INT           NOT NULL,
    filas_rechazadas    INT           NOT NULL DEFAULT 0,
    filas_cargadas      INT           NOT NULL,
    suma_origen         DECIMAL(18,2) NULL,
    suma_destino        DECIMAL(18,2) NULL,
    diferencia_suma     DECIMAL(18,2) NULL
);

CREATE TABLE ctl.rechazos_calidad (
    rechazo_id      INT IDENTITY(1,1) PRIMARY KEY,
    lote_id         INT           NOT NULL REFERENCES ctl.etl_lote_log(lote_id),
    tabla_origen    NVARCHAR(100) NOT NULL,
    clave_negocio   NVARCHAR(200) NULL,
    periodo_raw     NVARCHAR(50)  NULL,
    valor_raw       NVARCHAR(200) NULL,
    regla_calidad   NVARCHAR(80)  NOT NULL,
    accion_tomada   NVARCHAR(150) NOT NULL
);

CREATE TABLE ctl.diccionario_datos_gold (
    tabla_gold      NVARCHAR(80)  NOT NULL,
    columna         NVARCHAR(80)  NOT NULL,
    tipo_dato       NVARCHAR(40)  NOT NULL,
    descripcion     NVARCHAR(250) NOT NULL,
    origen_plata    NVARCHAR(120) NOT NULL,
    regla_negocio   NVARCHAR(150) NOT NULL
);
GO
