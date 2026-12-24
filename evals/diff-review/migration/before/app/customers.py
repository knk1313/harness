def create(conn, email):
    return conn.execute("INSERT INTO customers (email) VALUES (%s) RETURNING id", (email,)).fetchone()[0]
