import json
import time

from app.settings import API_TIMEOUT, API_URL, CACHE_SECONDS
from lib.http_client import Client

client = Client(API_URL, API_TIMEOUT)
_cache = {}


def today(city):
    saved = _cache.get(city)
    if saved and time.monotonic() - saved[0] < CACHE_SECONDS:
        return saved[1]
    value = json.loads(client.get(f"/weather/{city}"))
    _cache[city] = (time.monotonic(), value)
    return value
