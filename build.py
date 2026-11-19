"""Run the SQL files layer by layer, in name order within each layer."""
from pathlib import Path
import os
import sys
import duckdb

ROOT = Path(__file__).resolve().parent
os.chdir(ROOT)  # so 'data/...' paths inside the SQL files resolve from the project root

LAYERS = ["staging", "marts"]  # folders under sql/, in the order they must run

con = duckdb.connect(str(ROOT / "nursing.duckdb"))
ran = 0
for layer in LAYERS:
    for path in sorted((ROOT / "sql" / layer).glob("*.sql")):
        print(f"running {layer}/{path.name}")
        con.execute(path.read_text())
        ran += 1
con.close()

if ran == 0:
    sys.exit("No SQL files found. Expected them under sql/staging/ or sql/marts/.")
print(f"done: {ran} files")