import os
import sys

import pytest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "src"))
from run_queries import run_all  # noqa: E402


@pytest.fixture(scope="module")
def res(tmp_path_factory):
    out = tmp_path_factory.mktemp("out")
    return {k: v[0] for k, v in run_all(str(out / "t.db"), str(out)).items()}


def test_trial_balance_balances(res):
    tb = res["02_trial_balance"]
    assert tb.unadjusted_closing.sum() == 0
    assert tb.adjusted_closing.sum() == 0


def test_profit_ties_to_close_project(res):
    pl = res["03_profit_and_loss"].set_index("line_item")["amount"]
    assert pl["Profit before tax"] == 4_491_453
    assert pl["Profit for the period"] == 3_360_954


def test_balance_sheet_balances(res):
    bs = res["04_balance_sheet"].set_index("line_item")["amount"]
    assert bs["Total assets"] == bs["Total equity and liabilities"]


def test_ageing_ties_to_ledger(res):
    tb = res["02_trial_balance"].set_index("account_code")["adjusted_closing"]
    assert res["05_ar_ageing"].open_amount.sum() == tb[1100]
    assert res["07_ap_ageing"].open_amount.sum() == -tb[2000]


def test_finds_duplicate_payment(res):
    d = res["08_duplicate_payments"]
    assert set(d.voucher_no) == {"BP-0013", "BP-0038"}


def test_integrity_flags_only_the_zero_line(res):
    ic = res["01_integrity_checks"].set_index("check_name")["issues"]
    assert ic["Lines with a zero amount"] == 1
    assert ic.drop("Lines with a zero amount").sum() == 0


def test_bank_screen_finds_unrecorded_items(res):
    s = res["11_bank_vs_books_screen"]
    found = set(s.loc[s.finding == "In bank, not in books", "amount"])
    assert found == {354_165, -125_667, -1_180}
