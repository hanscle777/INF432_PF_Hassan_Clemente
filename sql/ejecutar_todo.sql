/*
===============================================================================
Proyecto Final INF432 - Sistema de Soporte a la Decision (Comercio Agropecuario)
Script Maestro: ejecutar_todo.sql
Modo de ejecucion (SQLCMD en SSMS o terminal desde la carpeta sql/):
    sqlcmd -S localhost -E -C -b -f 65001 -i "D:\Soporte para la toma de decisiones\PROYECTO_FINAL\sql\ejecutar_todo.sql"

Proposito (R9): Reconstruir completamente el Data Warehouse en una base vacia
                ejecutando en orden estricto Control -> Bronce -> Plata -> Oro
                y verificando doble ejecucion idempotente.
===============================================================================
*/
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

:setvar SQL_DIR "D:\Soporte para la toma de decisiones\PROYECTO_FINAL\sql"

PRINT '>>> [1/5] Creando Base de Datos, Esquemas y Tablas de Control...';
:r $(SQL_DIR)\00_base_y_esquemas\01_crear_bd_y_esquemas.sql
:r $(SQL_DIR)\00_base_y_esquemas\02_tablas_control.sql

PRINT '>>> [2/5] Construyendo y Cargando Capa Bronce...';
:r $(SQL_DIR)\01_bronze\01_bronze_ddl.sql
:r $(SQL_DIR)\01_bronze\02_bronze_load_sp.sql
:r $(SQL_DIR)\01_bronze\03_bronze_verificacion.sql

PRINT '>>> [3/5] Construyendo y Cargando Capa Plata...';
:r $(SQL_DIR)\02_silver\01_silver_ddl.sql
:r $(SQL_DIR)\02_silver\02_silver_load_sp.sql
:r $(SQL_DIR)\02_silver\03_silver_verificacion.sql

PRINT '>>> [4/5] Construyendo y Cargando Capa Oro (+ prueba de doble carga)...';
:r $(SQL_DIR)\03_gold\01_gold_ddl.sql
:r $(SQL_DIR)\03_gold\02_gold_dim_fecha_sp.sql
:r $(SQL_DIR)\03_gold\03_gold_load_sp.sql
:r $(SQL_DIR)\03_gold\04_gold_vistas_mineria.sql
:r $(SQL_DIR)\03_gold\05_gold_verificacion.sql

PRINT '>>> [5/5] Ejecutando Consultas Analiticas OLAP...';
:r $(SQL_DIR)\04_consultas\01_consultas_analiticas_olap.sql

PRINT '>>> RECONSTRUCCION COMPLETA DE BRONCE -> PLATA -> ORO FINALIZADA CON EXITO.';
GO
