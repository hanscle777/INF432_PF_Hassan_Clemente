-- 01_bronze_ddl.sql: 4 tablas crudas (1 por cada fuente original, todo texto sin cambios - R2)
USE DW_AgroExport;
GO

CREATE TABLE bronze.usda_gats_raw (
    partner_raw NVARCHAR(250), product_raw NVARCHAR(300), year_raw NVARCHAR(100), uom_raw NVARCHAR(100),
    jan_val NVARCHAR(100), jan_qty NVARCHAR(100), feb_val NVARCHAR(100), feb_qty NVARCHAR(100),
    mar_val NVARCHAR(100), mar_qty NVARCHAR(100), apr_val NVARCHAR(100), apr_qty NVARCHAR(100),
    may_val NVARCHAR(100), may_qty NVARCHAR(100), jun_val NVARCHAR(100), jun_qty NVARCHAR(100),
    jul_val NVARCHAR(100), jul_qty NVARCHAR(100), aug_val NVARCHAR(100), aug_qty NVARCHAR(100),
    sep_val NVARCHAR(100), sep_qty NVARCHAR(100), oct_val NVARCHAR(100), oct_qty NVARCHAR(100),
    nov_val NVARCHAR(100), nov_qty NVARCHAR(100), dec_val NVARCHAR(100), dec_qty NVARCHAR(100),
    total_val NVARCHAR(100), total_qty NVARCHAR(100), pct_val NVARCHAR(100), pct_qty NVARCHAR(100)
);

CREATE TABLE bronze.cmo_prices_raw (
    periodo_raw NVARCHAR(200),
    col_01 NVARCHAR(100), col_02 NVARCHAR(100), col_03 NVARCHAR(100), col_04 NVARCHAR(100), col_05 NVARCHAR(100),
    col_06 NVARCHAR(100), col_07 NVARCHAR(100), col_08 NVARCHAR(100), col_09 NVARCHAR(100), col_10 NVARCHAR(100),
    col_11 NVARCHAR(100), col_12 NVARCHAR(100), col_13 NVARCHAR(100), col_14 NVARCHAR(100), col_15 NVARCHAR(100),
    col_16 NVARCHAR(100), col_17 NVARCHAR(100), col_18 NVARCHAR(100), col_19 NVARCHAR(100), col_20 NVARCHAR(100),
    col_21 NVARCHAR(100), col_22 NVARCHAR(100), col_23 NVARCHAR(100), col_24 NVARCHAR(100), col_25 NVARCHAR(100),
    col_26 NVARCHAR(100), col_27 NVARCHAR(100), col_28 NVARCHAR(100), col_29 NVARCHAR(100), col_30 NVARCHAR(100),
    col_31 NVARCHAR(100), col_32 NVARCHAR(100), col_33 NVARCHAR(100), col_34 NVARCHAR(100), col_35 NVARCHAR(100),
    col_36 NVARCHAR(100), col_37 NVARCHAR(100), col_38 NVARCHAR(100), col_39 NVARCHAR(100), col_40 NVARCHAR(100),
    col_41 NVARCHAR(100), col_42 NVARCHAR(100), col_43 NVARCHAR(100), col_44 NVARCHAR(100), col_45 NVARCHAR(100),
    col_46 NVARCHAR(100), col_47 NVARCHAR(100), col_48 NVARCHAR(100), col_49 NVARCHAR(100), col_50 NVARCHAR(100),
    col_51 NVARCHAR(100), col_52 NVARCHAR(100), col_53 NVARCHAR(100), col_54 NVARCHAR(100), col_55 NVARCHAR(100),
    col_56 NVARCHAR(100), col_57 NVARCHAR(100), col_58 NVARCHAR(100), col_59 NVARCHAR(100), col_60 NVARCHAR(100),
    col_61 NVARCHAR(100), col_62 NVARCHAR(100), col_63 NVARCHAR(100), col_64 NVARCHAR(100), col_65 NVARCHAR(100),
    col_66 NVARCHAR(100), col_67 NVARCHAR(100), col_68 NVARCHAR(100), col_69 NVARCHAR(100), col_70 NVARCHAR(100),
    col_71 NVARCHAR(100)
);

CREATE TABLE bronze.faostat_items_raw (
    domain_code_raw NVARCHAR(50), domain_name_raw NVARCHAR(250),
    item_code_raw NVARCHAR(50),   item_name_raw NVARCHAR(350),
    description_raw NVARCHAR(MAX), cpc_code_raw NVARCHAR(200),
    hs_code_raw NVARCHAR(1000),   hs07_code_raw NVARCHAR(1000), hs12_code_raw NVARCHAR(1000)
);

CREATE TABLE bronze.faostat_country_groups_raw (
    country_group_code_raw NVARCHAR(50), country_group_raw NVARCHAR(200),
    group_m49_code_raw NVARCHAR(50),     country_code_raw NVARCHAR(50),
    country_name_raw NVARCHAR(200),      m49_code_raw NVARCHAR(50),
    iso2_code_raw NVARCHAR(50),          iso3_code_raw NVARCHAR(50)
);
GO
