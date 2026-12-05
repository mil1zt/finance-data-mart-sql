-- Trial balance at 31 Dec 2026: opening + ledger movements = unadjusted; + quarter-end adjustments = adjusted.
-- Debit balances positive, credit balances negative. Each closing column sums to zero.
SELECT a.account_code,
       a.account_name,
       a.schedule_iii_line,
       COALESCE(o.balance, 0)                                                           AS opening,
       COALESCE(SUM(CASE WHEN j.source = 'GL'  THEN j.debit - j.credit END), 0)          AS gl_movement,
       COALESCE(o.balance, 0)
         + COALESCE(SUM(CASE WHEN j.source = 'GL'  THEN j.debit - j.credit END), 0)      AS unadjusted_closing,
       COALESCE(SUM(CASE WHEN j.source = 'ADJ' THEN j.debit - j.credit END), 0)          AS adjustments,
       COALESCE(o.balance, 0) + COALESCE(SUM(j.debit - j.credit), 0)                     AS adjusted_closing
FROM dim_account a
LEFT JOIN fact_opening_balance o ON o.account_code = a.account_code
LEFT JOIN fact_journal j         ON j.account_code = a.account_code
GROUP BY a.account_code, a.account_name, a.schedule_iii_line, o.balance
ORDER BY a.account_code;
