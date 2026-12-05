-- Payables ageing at 31 Dec 2026 (after adjustments). Amounts shown as positive amounts owed.
WITH params AS (SELECT DATE('2026-12-31') AS as_at),
ap_lines AS (
    SELECT party_id, reference, posting_date AS doc_date, credit - debit AS amount
    FROM fact_journal WHERE account_code = 2000
    UNION ALL
    SELECT party_id, reference, document_date, amount
    FROM fact_opening_open_item WHERE ledger = 'AP'
),
open_items AS (
    SELECT party_id, reference, MIN(doc_date) AS doc_date, SUM(amount) AS open_amount
    FROM ap_lines
    GROUP BY party_id, reference
    HAVING ABS(SUM(amount)) > 0.5
)
SELECT p.party_name AS supplier,
       i.reference,
       i.doc_date,
       DATE(i.doc_date, '+' || p.credit_terms_days || ' days')               AS due_date,
       i.open_amount,
       CAST(julianday(params.as_at) - julianday(i.doc_date) AS INTEGER)       AS days_outstanding,
       CASE WHEN julianday(params.as_at) - julianday(i.doc_date) <= 30 THEN '0-30'
            WHEN julianday(params.as_at) - julianday(i.doc_date) <= 60 THEN '31-60'
            WHEN julianday(params.as_at) - julianday(i.doc_date) <= 90 THEN '61-90'
            ELSE '90+' END                                                   AS bucket
FROM open_items i
JOIN dim_party p USING (party_id)
CROSS JOIN params
ORDER BY supplier, i.doc_date;
