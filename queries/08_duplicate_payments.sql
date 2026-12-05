-- Possible duplicate payments: same supplier, same amount, same day, more than one bank payment (as posted).
WITH payments AS (
    SELECT j.voucher_no, j.posting_date, j.party_id, j.reference, j.credit AS amount,
           COUNT(*) OVER (PARTITION BY j.party_id, j.credit, j.posting_date) AS times_paid
    FROM fact_journal j
    WHERE j.account_code = 1010 AND j.source = 'GL' AND j.credit > 0 AND j.voucher_type = 'Payment'
)
SELECT p.party_name AS supplier, pay.reference, pay.posting_date, pay.amount, pay.voucher_no, pay.times_paid
FROM payments pay
JOIN dim_party p USING (party_id)
WHERE pay.times_paid > 1
ORDER BY pay.posting_date, pay.voucher_no;
