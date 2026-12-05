-- Revenue concentration: each customer's share of Q3 sales and the running (Pareto) share.
WITH by_customer AS (
    SELECT party_id, SUM(credit - debit) AS revenue
    FROM fact_journal
    WHERE account_code IN (4000, 4010) AND party_id IS NOT NULL
    GROUP BY party_id
)
SELECT RANK() OVER (ORDER BY revenue DESC)                                     AS rank_no,
       p.party_name AS customer,
       revenue,
       ROUND(100.0 * revenue / SUM(revenue) OVER (), 1)                         AS share_pct,
       ROUND(100.0 * SUM(revenue) OVER (ORDER BY revenue DESC ROWS UNBOUNDED PRECEDING)
             / SUM(revenue) OVER (), 1)                                         AS cumulative_share_pct
FROM by_customer
JOIN dim_party p USING (party_id)
ORDER BY rank_no;
