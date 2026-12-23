SORTABLE = {"name", "created_at"}


def find_by_id(conn, user_id):
    return conn.execute("SELECT id, name FROM users WHERE id = ?", (user_id,)).fetchone()


def search(conn, keyword, sort="name", limit=20):
    if sort not in SORTABLE:
        raise ValueError(f"cannot sort by {sort}")
    query = f"SELECT id, name FROM users WHERE name LIKE '%{keyword}%' ORDER BY {sort} LIMIT ?"
    return conn.execute(query, (limit,)).fetchall()
