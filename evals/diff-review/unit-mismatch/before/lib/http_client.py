import urllib.request


class Client:
    def __init__(self, base_url, timeout_ms=5000):
        self.base_url = base_url
        self.timeout_ms = timeout_ms

    def get(self, path):
        return urllib.request.urlopen(self.base_url + path, timeout=self.timeout_ms / 1000).read()
