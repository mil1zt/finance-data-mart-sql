-- Collection speed by customer for Q3, two ways:
--   dso_days          = closing receivable / amount invoiced in Q3 (incl. GST) x 92 days
--   avg_days_open     = average age of the customer's open invoices, weighted by amount
-- A customer whose Q3 invoices are all unpaid shows 92 on the first measure, so read the two together.
WITH params AS (SELECT DATE('2026-12-31') AS as_at),
invoiced AS (
    SELECT party_id, SUM(debit) AS invoiced
    FROM fact_journal
    WHERE account_code = 1100 AND voucher_type = 'Sales'
    GROUP BY party_id
),
ar_lines AS (
    SELECT party_id, reference, posting_date AS doc_date, debit - credit AS amount FROM fact_journal WHERE account_code = 1100
    UNION ALL
    SELECT party_id, reference, document_date, amount FROM fact_opening_open_item WHERE ledger = 'AR'
),
open_items AS (
    SELECT party_id, reference, MIN(doc_date) AS doc_date, SUM(amount) AS open_amount
    FROM ar_lines GROUP BY party_id, reference HAVING ABS(SUM(amount)) > 0.5
),
by_customer AS (
    SELECT party_id,
           SUM(open_amount) AS receivable,
           SUM(open_amount * (julianday((SELECT as_at FROM params)) - julianday(doc_date))) / SUM(open_amount) AS avg_days_open
    FROM open_items GROUP BY party_id
)
SELECT p.party_name AS customer,
       p.credit_terms_days,
       i.invoiced,
       COALESCE(c.receivable, 0)                                   AS receivable,
       ROUND(COALESCE(c.receivable, 0) * 92.0 / i.invoiced, 0)     AS dso_days,
       ROUND(c.avg_days_open, 0)                                   AS avg_days_open,
       RANK() OVER (ORDER BY COALESCE(c.receivable, 0) * 1.0 / i.invoiced DESC) AS slowest_rank
FROM invoiced i
JOIN dim_party p USING (party_id)
LEFT JOIN by_customer c USING (party_id)
ORDER BY slowest_rank;
