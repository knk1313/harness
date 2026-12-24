from app.locks import FileLock


def sync(store, remote):
    lock = FileLock("/tmp/sync.lock")
    if not lock.acquire():
        return "busy"
    try:
        store.save(remote.fetch())
        return "done"
    finally:
        lock.release()
