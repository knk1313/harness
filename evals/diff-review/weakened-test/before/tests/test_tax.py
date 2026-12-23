from decimal import Decimal

from src.tax import tax


def test_rounds_down_to_a_whole_yen():
    assert tax(Decimal("105"), Decimal("0.10")) == Decimal("10")
