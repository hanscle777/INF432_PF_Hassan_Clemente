# Del Dato Operacional a la Decisión en el Comercio Exterior Agroindustrial
**INF432 · Sistemas para el Soporte a la Toma de Decisiones (UAGRM — FICCT)**

---

## 1. Integrantes y Contexto Organizacional
* **Integrante:** Hassan Efraín Clemente Padilla (Registro: `221179992`)
* **Rubro:** Comercio exterior y logística agroindustrial de *commodities* agrícolas.
* **Escenario empresarial:** **AgroExport Global Corp.** (comercializadora y exportadora internacional de granos, oleaginosas y derivados agroindustriales hacia cinco bloques regionales destino).

---

## 2. Decisiones de Negocio Apoyadas
1. **D1 (Operaciones y Logística — Mensual):** Planificación de cupos navieros, silos portuarios y flujo de caja FOB mediante **Prophet** (`MAPE = 6,59 %`, modelo ganador) y **SARIMAX**.
2. **D2 (Dirección de Exportaciones — Trimestral):** Segmentación estratégica de las 311 combinaciones Región × Producto en 4 grupos mediante **K-Means** (`C0 Anclas Estratégicas Masivas` concentra el `97,4 %` de la facturación).
3. **D3 (Pricing y Finanzas — Pre-embarque):** Clasificación preventiva de embarques con riesgo de venderse por debajo de la cotización internacional del Banco Mundial mediante **Árbol de Decisión** (`ROC-AUC = 0,894`, `Accuracy = 82,02 %`).

---

## 3. Fuentes de Datos Citas APA 7 (`2021–2025`, 60 meses)
1. **USDA Foreign Agricultural Service [USDA FAS]. (2026).** *Global Agricultural Trade System (GATS) — U.S. Census Bureau Trade Data* (`data/raw/GATSPublish.xls`, `14 037` hechos mensuales limpios HS6). https://apps.fas.usda.gov/gats/
2. **World Bank. (2026).** *Commodity Markets Outlook: Historical monthly price data (The Pink Sheet)* (`data/raw/CMO-Historical-Data-Monthly.xlsx`, licencia CC BY 4.0). https://www.worldbank.org/en/research/commodity-markets
3. **Food and Agriculture Organization of the United Nations [FAO]. (2026).** *FAOSTAT Definitions and Standards — Items and Country Groups* (`data/raw/FAOSTAT_data_12-2-2026.csv` y `FAOSTAT_data_12-2-2026 country group.csv`, licencia CC BY-NC-SA 3.0 IGO). https://www.fao.org/faostat/

---

## 4. Estructura del Repositorio (Sección 6.2)
```text
INF432_PF_Hassan_Clemente/
├── README.md
├── .gitignore
├── data/
│   ├── raw/                     # 4 fuentes originales sin modificar
│   └── processed/               # Extracción plana 1:1 para BULK INSERT en Bronce
├── sql/
│   ├── 00_base_y_esquemas/      # BD DW_AgroExport y esquemas ctl, bronze, silver, gold
│   ├── 01_bronze/               # 4 tablas crudas y bronze.sp_cargar_bronze
│   ├── 02_silver/               # 4 tablas limpias, silver.sp_cargar_silver y rechazos
│   ├── 03_gold/                 # Modelo estrella (1 hecho + 4 dims), vistas y gold.sp_cargar_gold
│   ├── 04_consultas/            # 5 consultas OLAP (ROLLUP, CUBE) y funciones de ventana
│   └── ejecutar_todo.sql        # Carga completa reproducible: Bronce -> Plata -> Oro
├── mineria/
│   ├── requirements.txt
│   ├── 01_prophet.ipynb
│   ├── 02_arima_y_comparacion.ipynb
│   ├── 03_kmeans_segmentacion.ipynb
│   └── 04_arbol_decision_riesgo.ipynb
├── powerbi/
│   ├── INF432_PF_G_Hassan_Clemente_Informes.pbix
│   └── INF432_PF_G_Hassan_Clemente_Informes.pdf
└── docs/
    ├── INF432_PF_G_Hassan_Clemente_Informe.docx / .pdf
    ├── INF432_PF_G_Hassan_Clemente_Bitacora_ETL.docx / .pdf
    └── INF432_PF_G_Hassan_Clemente_Diapositivas.pptx / .pdf
```

---

## 5. Cómo Reconstruir Todo desde Cero (R9)
1. **Instalar librerías de Python:**
   ```powershell
   pip install -r mineria/requirements.txt
   ```
2. **Exportar hojas Excel crudas 1:1 a CSV plano (para `BULK INSERT`):**
   ```powershell
   python data/processed/00_extraer_excel_a_csv_crudo.py
   ```
3. **Reconstruir la base `DW_AgroExport` vacía y cargar `Bronce → Plata → Oro` (incluye prueba de doble carga sin duplicar):**
   ```powershell
   sqlcmd -S localhost -E -C -b -f 65001 -i "sql/ejecutar_todo.sql"
   ```
4. **Ejecutar los 4 notebooks en orden (`01` a `04`):**
   Leen únicamente vistas del esquema `gold` y escriben sus pronósticos, segmentos y alertas de vuelta en `gold`.
5. **Actualizar Power BI Desktop:**
   Abrir `powerbi/INF432_PF_G_Hassan_Clemente_Informes.pbix` (conectado a `localhost` → `DW_AgroExport` → esquema `gold`) y presionar **Actualizar**.
