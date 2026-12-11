"""Builds ecommerce.db from sql/ and exports every analysis query to results/*.csv"""
import csv, os, re, sqlite3

ROOT = os.path.dirname(os.path.abspath(__file__))
DB = os.path.join(ROOT, "ecommerce.db")
if os.path.exists(DB):
    os.remove(DB)

con = sqlite3.connect(DB)
for f in ("01_schema.sql", "02_seed.sql"):
    con.executescript(open(os.path.join(ROOT, "sql", f), encoding="utf-8").read())

text = open(os.path.join(ROOT, "sql", "03_analysis.sql"), encoding="utf-8").read()
blocks = re.split(r"^-- @query: (\w+)\s*$", text, flags=re.M)[1:]
os.makedirs(os.path.join(ROOT, "results"), exist_ok=True)

for name, sql in zip(blocks[::2], blocks[1::2]):
    cur = con.execute(sql)
    cols = [d[0] for d in cur.description]
    rows = cur.fetchall()
    with open(os.path.join(ROOT, "results", f"{name}.csv"), "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh); w.writerow(cols); w.writerows(rows)
    print(f"\n== {name} ({len(rows)} rows) ==")
    print(" | ".join(cols))
    for r in rows[:12]:
        print(" | ".join(str(v) for v in r))
con.close()
