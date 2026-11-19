"""Export every mart table to exports/ as CSV (and Parquet) for Power BI."""
from pathlib import Path
import duckdb

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "exports"
OUT.mkdir(exist_ok=True)

con = duckdb.connect(str(ROOT / "nursing.duckdb"), read_only=True)
marts = [r[0] for r in con.execute(
    "SELECT table_name FROM information_schema.tables WHERE table_name LIKE 'mart_%' ORDER BY 1").fetchall()]
if not marts:
    raise SystemExit("No mart tables found. Run build.py first.")

for name in marts:
    rows = con.execute(f"SELECT count(*) FROM {name}").fetchone()[0]
    con.execute(f"COPY {name} TO '{(OUT / f'{name}.csv').as_posix()}' (HEADER, DELIMITER ',')")
    con.execute(f"COPY {name} TO '{(OUT / f'{name}.parquet').as_posix()}' (FORMAT PARQUET)")
    print(f"exported {name}: {rows:,} rows")
con.close()
