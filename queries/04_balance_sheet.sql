-- Balance sheet at 31 Dec 2026 by Schedule III line (adjusted). Assets positive, equity and liabilities positive.
-- Current-period profit is added to Other equity, so total assets must equal total equity and liabilities.
WITH bal AS (
    SELECT a.schedule_iii_line,
           a.account_type,
           COALESCE(o.balance, 0) + COALESCE(SUM(j.debit - j.credit), 0) AS closing
    FROM dim_account a
    LEFT JOIN fact_opening_balance o ON o.account_code = a.account_code
    LEFT JOIN fact_journal j         ON j.account_code = a.account_code
    GROUP BY a.account_code, a.schedule_iii_line, a.account_type, o.balance
),
profit AS (
    SELECT -SUM(closing) AS pat FROM bal WHERE account_type IN ('Income', 'Expense', 'Tax')
),
lines AS (
    SELECT 'Assets' AS side, schedule_iii_line AS line_item, SUM(closing) AS amount
    FROM bal WHERE account_type = 'Asset' GROUP BY schedule_iii_line
    UNION ALL
    SELECT 'Equity and liabilities', schedule_iii_line,
           -SUM(closing) + CASE WHEN schedule_iii_line = 'Other equity' THEN (SELECT pat FROM profit) ELSE 0 END
    FROM bal WHERE account_type IN ('Equity', 'Liability') GROUP BY schedule_iii_line
)
SELECT side, line_item, amount FROM (
    SELECT side, line_item, amount, 0 AS is_total FROM lines
    UNION ALL
    SELECT side, 'Total ' || LOWER(side), SUM(amount), 1 FROM lines GROUP BY side
)
ORDER BY side, is_total, line_item;
