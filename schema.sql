-- Finance data mart: a small star schema for a general ledger.
-- Tested on SQLite 3.25+ (window functions). Ports to PostgreSQL with minor date-function changes.

DROP TABLE IF EXISTS fact_journal;
DROP TABLE IF EXISTS fact_opening_balance;
DROP TABLE IF EXISTS fact_opening_open_item;
DROP TABLE IF EXISTS fact_bank_statement;
DROP TABLE IF EXISTS dim_account;
DROP TABLE IF EXISTS dim_party;

CREATE TABLE dim_account (
    account_code      INTEGER PRIMARY KEY,
    account_name      TEXT NOT NULL,
    account_type      TEXT NOT NULL CHECK (account_type IN ('Asset','Liability','Equity','Income','Expense','Tax')),
    schedule_iii_line TEXT NOT NULL
);

CREATE TABLE dim_party (
    party_id          TEXT PRIMARY KEY,
    party_name        TEXT NOT NULL UNIQUE,
    party_type        TEXT NOT NULL CHECK (party_type IN ('Customer','Supplier','Other')),
    state_code        TEXT,
    credit_terms_days INTEGER
);

-- One row per journal line. Debits and credits are both non-negative; a line carries one or the other.
CREATE TABLE fact_journal (
    line_id       TEXT PRIMARY KEY,
    voucher_no    TEXT NOT NULL,
    voucher_type  TEXT NOT NULL,
    posting_date  DATE NOT NULL,
    party_id      TEXT REFERENCES dim_party(party_id),
    reference     TEXT,
    narration     TEXT,
    account_code  INTEGER NOT NULL REFERENCES dim_account(account_code),
    debit         NUMERIC NOT NULL DEFAULT 0 CHECK (debit  >= 0),
    credit        NUMERIC NOT NULL DEFAULT 0 CHECK (credit >= 0),
    source        TEXT NOT NULL CHECK (source IN ('GL','ADJ'))   -- GL = as posted, ADJ = quarter-end adjustments
);

CREATE TABLE fact_opening_balance (
    account_code INTEGER PRIMARY KEY REFERENCES dim_account(account_code),
    balance      NUMERIC NOT NULL            -- debit positive, credit negative
);

CREATE TABLE fact_opening_open_item (
    ledger        TEXT NOT NULL CHECK (ledger IN ('AR','AP')),
    reference     TEXT NOT NULL,
    document_date DATE NOT NULL,
    party_id      TEXT NOT NULL REFERENCES dim_party(party_id),
    amount        NUMERIC NOT NULL
);

CREATE TABLE fact_bank_statement (
    bank_line_id TEXT PRIMARY KEY,
    txn_date     DATE NOT NULL,
    description  TEXT,
    amount       NUMERIC NOT NULL            -- money in positive, money out negative
);

CREATE INDEX ix_journal_account ON fact_journal(account_code);
CREATE INDEX ix_journal_party   ON fact_journal(party_id, reference);
CREATE INDEX ix_journal_date    ON fact_journal(posting_date);

-- Helper view: signed amount (debit positive) for every line.
DROP VIEW IF EXISTS v_journal;
CREATE VIEW v_journal AS
SELECT j.*, j.debit - j.credit AS amount, a.account_name, a.account_type, a.schedule_iii_line
FROM fact_journal j JOIN dim_account a USING (account_code);
