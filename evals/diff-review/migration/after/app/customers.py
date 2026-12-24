PLANS = ("free", "pro")


def create(conn, email, plan="free"):
    if plan not in PLANS:
        raise ValueError(f"unknown plan: {plan}")
    return conn.execute(
        "INSERT INTO customers (email, plan) VALUES (%s, %s) RETURNING id", (email, plan)
    ).fetchone()[0]


def count_by_plan(conn):
    return dict(conn.execute("SELECT plan, count(*) FROM customers GROUP BY plan").fetchall())
