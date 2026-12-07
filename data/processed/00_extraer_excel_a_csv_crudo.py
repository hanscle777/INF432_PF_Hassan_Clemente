"""Exporta 1:1 sin limpieza las hojas requeridas de GATSPublish.xls y CMO.xlsx a CSV plano para BULK INSERT en Bronce."""
from pathlib import Path
import csv, openpyxl, xlrd

BASE_DIR = Path(__file__).resolve().parent.parent
RAW_DIR, OUT_DIR = BASE_DIR / "raw", Path(__file__).resolve().parent

def txt(v):
    if v is None: return ""
    if isinstance(v, float) and v.is_integer(): return str(int(v))
    return str(v).replace("\r\n", " ").replace("\n", " ").replace("\r", " ")

# 1. USDA GATS (2576 x 32)
sh = xlrd.open_workbook(str(RAW_DIR / "GATSPublish.xls")).sheet_by_name("GATS Data")
with open(OUT_DIR / "gats_publish_raw.csv", "w", encoding="utf-8", newline="") as f:
    w = csv.writer(f, lineterminator="\r\n")
    for r in range(sh.nrows):
        w.writerow([txt(sh.cell_value(r, c) if c < sh.ncols else "") for c in range(32)])

# 2. Banco Mundial CMO - Monthly Prices (809 x 72)
wb = openpyxl.load_workbook(str(RAW_DIR / "CMO-Historical-Data-Monthly.xlsx"), data_only=True, read_only=True)
ws = wb["Monthly Prices"]
with open(OUT_DIR / "cmo_monthly_prices_raw.csv", "w", encoding="utf-8", newline="") as f:
    w = csv.writer(f, lineterminator="\r\n")
    for row in ws.iter_rows(min_row=1, max_row=809, min_col=1, max_col=72, values_only=True):
        w.writerow([txt(v) for v in row])
wb.close()
print("[OK] Archivos planos crudos generados (gats_publish_raw.csv y cmo_monthly_prices_raw.csv).")
