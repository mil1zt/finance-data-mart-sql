"""Create finance.db from schema.sql and the CSVs in data/."""
import csv
import os
import sqlite3
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOADS = [  # (table, csv file)
    ("dim_account", "accounts.csv"),
    ("dim_party", "parties.csv"),
    ("fact_opening_balance", "opening_balances.csv"),
    ("fact_opening_open_item", "opening_open_items.csv"),
    ("fact_journal", "journal_lines.csv"),
    ("fact_bank_statement", "bank_statement.csv"),
]


def build(db_path):
    if os.path.exists(db_path):
        os.remove(db_path)
    con = sqlite3.connect(db_path)
    con.execute("PRAGMA foreign_keys = ON")
    with open(os.path.join(ROOT, "schema.sql")) as f:
        con.executescript(f.read())
    for table, fname in LOADS:
        with open(os.path.join(ROOT, "data", fname), newline="") as f:
            rows = list(csv.DictReader(f))
        cols = list(rows[0].keys())
        vals = [[(r[c] if r[c] != "" else None) for c in cols] for r in rows]
        con.executemany(f"INSERT INTO {table} ({','.join(cols)}) VALUES ({','.join('?' * len(cols))})", vals)
        print(f"  {table:<24} {len(rows):>5} rows")
    con.commit()
    return con


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "output", "finance.db"))
