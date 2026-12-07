-- 01_crear_bd_y_esquemas.sql: Crea la BD DW_AgroExport y los 4 esquemas requeridos (R2)
USE master;
GO

IF EXISTS (SELECT 1 FROM sys.databases WHERE name = N'DW_AgroExport')
BEGIN
    ALTER DATABASE DW_AgroExport SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE DW_AgroExport;
END;
GO

CREATE DATABASE DW_AgroExport;
GO

USE DW_AgroExport;
GO

CREATE SCHEMA ctl;
GO
CREATE SCHEMA bronze;
GO
CREATE SCHEMA silver;
GO
CREATE SCHEMA gold;
GO
