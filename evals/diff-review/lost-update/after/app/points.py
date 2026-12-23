class NotEnoughPoints(Exception):
    pass


def balance(conn, user_id):
    return conn.execute("SELECT points FROM users WHERE id = ?", (user_id,)).fetchone()[0]


def spend(conn, user_id, amount):
    if amount <= 0:
        raise ValueError("amount must be positive")
    current = balance(conn, user_id)
    if current < amount:
        raise NotEnoughPoints(user_id)
    conn.execute("UPDATE users SET points = ? WHERE id = ?", (current - amount, user_id))
    conn.commit()
