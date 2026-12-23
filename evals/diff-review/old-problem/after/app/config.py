import json


def load(path):
    try:
        with open(path) as f:
            return json.load(f)
    except:
        return {}


def get(config, dotted, default=None):
    value = config
    for key in dotted.split("."):
        if not isinstance(value, dict) or key not in value:
            return default
        value = value[key]
    return value
