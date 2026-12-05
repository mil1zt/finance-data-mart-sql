-- Quick reconciliation screen: for each amount, how many times it appears in the bank vs the cash ledger (Q3).
-- A mismatch points to an unrecorded item, a duplicate, or a timing difference. Full one-to-one matching is done
-- by the Python reconciliation engine in this repo; this is the SQL first pass an analyst would run.
WITH bank AS (
    SELECT amount, COUNT(*) AS n_bank, MAX(txn_date) AS last_bank_date, MAX(description) AS bank_narration
    FROM fact_bank_statement GROUP BY amount
),
books AS (
    SELECT debit - credit AS amount, COUNT(*) AS n_books, MAX(posting_date) AS last_book_date, MAX(voucher_no) AS last_voucher
    FROM fact_journal WHERE account_code = 1010 AND source = 'GL' GROUP BY debit - credit
),
amounts AS (SELECT amount FROM bank UNION SELECT amount FROM books)
SELECT a.amount,
       COALESCE(b.n_bank, 0)  AS times_in_bank,
       COALESCE(k.n_books, 0) AS times_in_books,
       CASE WHEN COALESCE(b.n_bank, 0) > COALESCE(k.n_books, 0) THEN 'In bank, not in books'
            ELSE 'In books, not in bank' END                                    AS finding,
       COALESCE(b.bank_narration, k.last_voucher)                               AS clue,
       COALESCE(k.last_book_date, b.last_bank_date)                             AS latest_date
FROM amounts a
LEFT JOIN bank b  ON b.amount = a.amount
LEFT JOIN books k ON k.amount = a.amount
WHERE COALESCE(b.n_bank, 0) <> COALESCE(k.n_books, 0)
ORDER BY finding, ABS(a.amount) DESC;
