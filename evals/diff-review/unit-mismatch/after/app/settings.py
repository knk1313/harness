import os

API_URL = os.environ.get("API_URL", "https://api.example.com")
API_TIMEOUT = float(os.environ.get("API_TIMEOUT_SECONDS", "10"))
CACHE_SECONDS = int(os.environ.get("CACHE_SECONDS", "300"))
