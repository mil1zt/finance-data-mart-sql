# Finance Data Mart in SQL

A general ledger loaded into a small star schema, with a library of SQL queries an accounting or FP&A team actually runs: integrity checks, trial balance, P&L and balance sheet, ageing, DSO, duplicate-payment detection, revenue trend, customer concentration and a bank-vs-books screen.

The data is one quarter (Q3 FY 2026-27) for a fictional trading company: 802 journal lines, 47 accounts, 40 parties. Every output ties to the hand-built [quarter-end close](https://github.com/mil1zt/accounting-portfolio/tree/main/P1-Quarter-End-Close): same PBT (₹44,91,453), same receivables (₹1,40,29,758), same payables.

![DSO by customer](images/dso_by_customer.png)

## Schema

```
dim_account (account_code PK, account_name, account_type, schedule_iii_line)
dim_party   (party_id PK, party_name, party_type, state_code, credit_terms_days)
        │                              │
        └──────────┐        ┌──────────┘
                fact_journal (line_id PK, voucher_no, voucher_type, posting_date,
                              party_id FK, reference, narration, account_code FK,
                              debit, credit, source: GL | ADJ)
fact_opening_balance (account_code, balance)
fact_opening_open_item (ledger AR|AP, reference, document_date, party_id, amount)
fact_bank_statement (bank_line_id, txn_date, description, amount)
```

Constraints do part of the accountant's job: account types are restricted, debits and credits can't be negative, and journal lines must point to a real account and party.

## The queries

| # | Query | Technique | What it shows |
|---|---|---|---|
| 01 | Integrity checks | Scalar subqueries, `UNION ALL` | Unbalanced vouchers, lines with both debit and credit, zero lines, out-of-period dates, orphan accounts |
| 02 | Trial balance | `LEFT JOIN`, conditional aggregation | Opening → unadjusted → adjusted, by account |
| 03 | Profit and loss | CTEs, sign presentation | Schedule III P&L with PBT and profit |
| 04 | Balance sheet | CTEs, derived equity | Assets = equity + liabilities |
| 05 | Receivables ageing | Open-item matching on party + reference, `julianday` | Buckets and overdue status |
| 06 | DSO by customer | Weighted averages, `RANK()` | Two views of collection speed |
| 07 | Payables ageing | Same open-item logic | Ties to the payables control account |
| 08 | Duplicate payments | `COUNT(*) OVER (PARTITION BY …)` | The ₹5,74,424 supplier payment made twice |
| 09 | Revenue trend | `LAG()` | Month-on-month change (Nov –26.6%) |
| 10 | Customer concentration | Running `SUM() OVER` | Top 4 customers = 51% of revenue |
| 11 | Bank vs books screen | Full outer comparison via `UNION` | Items in the bank but not the books, and vice versa |

## What the queries found

- **Integrity check:** one zero-value line in December's GST set-off voucher. It's harmless but shouldn't exist; the query is built to catch exactly this.
- **Duplicate payment:** BP-0013 and BP-0038, Shree Balaji Tools, ₹5,74,424 each, same day.
- **Bank screen:** a ₹3,54,165 customer receipt, a December EMI and December bank charges in the bank but not in the books.
- **Collections:** Chennai Conveyor and Kurnool Power haven't paid any Q3 invoice yet (still within terms); Medak Auto Components' open invoices are the oldest on average, at 42 days.

![Bank vs books screen](images/bank_vs_books.png)

## Run it

```bash
pip install -r requirements.txt
python src/run_queries.py        # builds output/finance.db, runs all queries, writes CSVs + one Excel workbook
python -m pytest -q tests        # 7 tests: TB balances, PBT ties, BS balances, ageing ties, duplicate found, ...
```

Written for SQLite (3.25+, window functions). Each query is plain SQL and ports to PostgreSQL with minor date-function changes (`julianday` → date arithmetic).

## Files

```
schema.sql                    tables, constraints, indexes, v_journal view
data/                         CSV extracts of the ledger, accounts, parties, opening balances, bank statement
queries/01 … 11_*.sql         the query library
src/build_db.py               creates the database and loads the CSVs
src/run_queries.py            runs every query, writes output/*.csv and finance_data_mart_results.xlsx
tests/test_queries.py         pytest suite
```

*The company, parties and figures are fictional (simulated data).*

## Related projects

- [Automated Bank Reconciliation Engine (Python)](https://github.com/mil1zt/bank-reconciliation-engine)
- [Payments Settlement Reconciliation (Python + SQL)](https://github.com/mil1zt/payments-settlement-reconciliation)
- [MIS Dashboard in Power BI](https://github.com/mil1zt/power-bi-mis-dashboard)
- [Accounting portfolio: close, GST/TDS and audit working papers in Excel](https://github.com/mil1zt/accounting-portfolio)
