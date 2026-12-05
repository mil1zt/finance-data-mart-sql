-- Monthly revenue (net of returns) with month-on-month change.
WITH monthly AS (
    SELECT STRFTIME('%Y-%m', posting_date) AS month,
           SUM(CASE WHEN account_code = 4000 THEN credit - debit ELSE 0 END)  AS gross_sales,
           SUM(CASE WHEN account_code = 4010 THEN debit - credit ELSE 0 END)  AS returns
    FROM fact_journal
    WHERE account_code IN (4000, 4010)
    GROUP BY STRFTIME('%Y-%m', posting_date)
)
SELECT month,
       gross_sales,
       returns,
       gross_sales - returns                                                   AS net_revenue,
       LAG(gross_sales - returns) OVER (ORDER BY month)                        AS previous_month,
       ROUND(100.0 * ((gross_sales - returns) - LAG(gross_sales - returns) OVER (ORDER BY month))
             / LAG(gross_sales - returns) OVER (ORDER BY month), 1)            AS mom_change_pct
FROM monthly
ORDER BY month;
