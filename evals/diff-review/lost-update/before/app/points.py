def balance(conn, user_id):
    return conn.execute("SELECT points FROM users WHERE id = ?", (user_id,)).fetchone()[0]
