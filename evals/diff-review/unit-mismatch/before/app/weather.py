import json

from app.settings import API_URL
from lib.http_client import Client

client = Client(API_URL)


def today(city):
    return json.loads(client.get(f"/weather/{city}"))
