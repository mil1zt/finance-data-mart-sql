-- Statement of Profit and Loss for Q3, by Schedule III line, after quarter-end adjustments.
-- Income shown positive, expenses positive; PBT and PAT derived at the end.
WITH lines AS (
    SELECT a.schedule_iii_line,
           a.account_type,
           SUM(j.debit - j.credit) AS net_debit
    FROM fact_journal j
    JOIN dim_account a USING (account_code)
    WHERE a.account_type IN ('Income', 'Expense', 'Tax')
    GROUP BY a.schedule_iii_line, a.account_type
),
presented AS (
    SELECT schedule_iii_line AS line_item,
           account_type,
           CASE WHEN account_type = 'Income' THEN -net_debit ELSE net_debit END AS amount,
           CASE account_type WHEN 'Income' THEN 1 WHEN 'Expense' THEN 2 ELSE 4 END AS sort_key
    FROM lines
)
SELECT line_item, amount FROM (
    SELECT line_item, amount, sort_key FROM presented
    UNION ALL
    SELECT 'Profit before tax',
           SUM(CASE WHEN account_type = 'Income' THEN amount WHEN account_type = 'Expense' THEN -amount ELSE 0 END), 3
    FROM presented
    UNION ALL
    SELECT 'Profit for the period',
           SUM(CASE WHEN account_type = 'Income' THEN amount ELSE -amount END), 5
    FROM presented
) ORDER BY sort_key, line_item;
