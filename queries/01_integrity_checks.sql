-- Data-quality gate: every count should be zero before anyone reports from this ledger.
WITH voucher_balance AS (
    SELECT voucher_no, SUM(debit) - SUM(credit) AS diff
    FROM fact_journal
    GROUP BY voucher_no
)
SELECT 'Vouchers where debits <> credits' AS check_name,
       (SELECT COUNT(*) FROM voucher_balance WHERE ABS(diff) > 0.005) AS issues
UNION ALL
SELECT 'Lines carrying both a debit and a credit',
       (SELECT COUNT(*) FROM fact_journal WHERE debit > 0 AND credit > 0)
UNION ALL
SELECT 'Lines with a zero amount',
       (SELECT COUNT(*) FROM fact_journal WHERE debit = 0 AND credit = 0)
UNION ALL
SELECT 'Lines dated outside Q3 (1 Oct - 31 Dec 2026)',
       (SELECT COUNT(*) FROM fact_journal WHERE posting_date NOT BETWEEN '2026-10-01' AND '2026-12-31')
UNION ALL
SELECT 'Lines posted to an account not in the chart of accounts',
       (SELECT COUNT(*) FROM fact_journal j WHERE NOT EXISTS (SELECT 1 FROM dim_account a WHERE a.account_code = j.account_code))
UNION ALL
SELECT 'Receivable or payable lines without a party',
       (SELECT COUNT(*) FROM fact_journal WHERE account_code IN (1100, 2000) AND party_id IS NULL)
UNION ALL
SELECT 'Opening trial balance out of balance (count)',
       (SELECT CASE WHEN ABS(SUM(balance)) > 0.005 THEN 1 ELSE 0 END FROM fact_opening_balance);
