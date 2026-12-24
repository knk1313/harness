from decimal import Decimal, ROUND_DOWN


def tax(amount: Decimal, rate: Decimal) -> Decimal:
    return (amount * rate).quantize(Decimal("1"), rounding=ROUND_DOWN)
