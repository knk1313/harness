from app.locks import FileLock


def changed_since(items, last):
    if last is None:
        return items
    return [item for item in items if item["updated_at"] > last]


def sync(store, remote, dry_run=False):
    lock = FileLock("/tmp/sync.lock")
    if not lock.acquire():
        return "busy"
    last = store.last_synced_at()
    items = changed_since(remote.fetch(), last)
    if not items:
        return "nothing to do"
    try:
        if dry_run:
            return f"would save {len(items)}"
        store.save(items)
        store.mark_synced(max(item["updated_at"] for item in items))
        return "done"
    finally:
        lock.release()
