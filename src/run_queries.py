"""Build the database, run every query in queries/, and write CSVs plus one CFI-style Excel workbook."""
import glob
import os
import sqlite3
import sys

import pandas as pd
from openpyxl import Workbook
from openpyxl.styles import Alignment

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_db import build  # noqa: E402
from style import F, band, header, widths, NUM  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "output")
TITLES = {
    "01_integrity_checks": ("Integrity Checks", "Data-quality gate: every count should be zero before reporting"),
    "02_trial_balance": ("Trial Balance", "Opening + ledger movements = unadjusted; + quarter-end adjustments = adjusted"),
    "03_profit_and_loss": ("Statement of Profit and Loss", "Q3 FY27 by Schedule III line, after adjustments"),
    "04_balance_sheet": ("Balance Sheet", "31 Dec 2026 by Schedule III line, after adjustments"),
    "05_ar_ageing": ("Receivables Ageing", "Open items by party and reference at 31 Dec 2026"),
    "06_dso_by_customer": ("DSO by Customer", "Closing receivable / Q3 invoicing x 92 days, and amount-weighted age of open invoices"),
    "07_ap_ageing": ("Payables Ageing", "Open items by party and reference at 31 Dec 2026"),
    "08_duplicate_payments": ("Duplicate Payments", "Same supplier, amount and day paid more than once (window function)"),
    "09_monthly_revenue_trend": ("Monthly Revenue Trend", "Net revenue by month with month-on-month change (LAG)"),
    "10_customer_pareto": ("Customer Concentration", "Share of Q3 revenue and running Pareto share"),
    "11_bank_vs_books_screen": ("Bank vs Books Screen", "Amounts appearing a different number of times in the bank and the cash ledger"),
}
MONEY_HINTS = ("amount", "opening", "movement", "closing", "adjust", "invoiced", "receivable", "revenue", "sales", "returns", "previous")


def run_all(db_path=None, out=OUT):
    os.makedirs(out, exist_ok=True)
    con = build(db_path or os.path.join(out, "finance.db"))
    results = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "queries", "*.sql"))):
        name = os.path.splitext(os.path.basename(path))[0]
        with open(path) as f:
            sql = f.read()
        df = pd.read_sql(sql, con)
        results[name] = (df, sql.splitlines()[0].lstrip("- ").strip())
        df.to_csv(os.path.join(out, f"{name}.csv"), index=False)
    write_excel(results, os.path.join(out, "finance_data_mart_results.xlsx"))
    return results


def write_excel(results, path):
    wb = Workbook()
    wb.remove(wb.active)
    for name, (df, title) in results.items():
        ws = wb.create_sheet(name[:31])
        width = max(len(df.columns), 4)
        t, sub = TITLES.get(name, (name, title))
        band(ws, t, sub + "  |  INR", f"Q-{name[:2]}", width)
        header(ws, 4, [c.replace("_", " ").capitalize() for c in df.columns])
        for i, row in enumerate(df.itertuples(index=False), start=5):
            for j, v in enumerate(row, 1):
                c = ws.cell(i, j, None if pd.isna(v) else v)
                c.font = F(9)
                if isinstance(v, (int, float)) and any(h in df.columns[j - 1] for h in MONEY_HINTS):
                    c.number_format = NUM
        widths(ws, [max(12, min(46, int(df[c].astype(str).str.len().max() * 1.1) + 2)) if len(df) else 14 for c in df.columns])
        ws.freeze_panes = "A5"
    wb.save(path)


if __name__ == "__main__":
    res = run_all()
    tb = res["02_trial_balance"][0]
    pl = res["03_profit_and_loss"][0].set_index("line_item")["amount"]
    print("\nChecks")
    print(f"  Trial balance sums to zero (unadjusted / adjusted): {tb.unadjusted_closing.sum():,.0f} / {tb.adjusted_closing.sum():,.0f}")
    print(f"  Profit before tax: {pl['Profit before tax']:,.0f}   Profit for the period: {pl['Profit for the period']:,.0f}")
    print(f"  Integrity issues: {int(res['01_integrity_checks'][0].issues.sum())}")
    print(f"  Duplicate payment lines found: {len(res['08_duplicate_payments'][0])}")
    print(f"Results written to {OUT}/")
