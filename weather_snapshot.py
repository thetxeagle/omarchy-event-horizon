"""Fetch current conditions using the location set by Omarchy's weather widget."""

import json
import os
from pathlib import Path
import subprocess
import time
from urllib.parse import quote, urlencode


PLUGIN_SETTINGS = Path("omarchy/event-horizon.json")
MAX_SETTINGS_BYTES = 32 * 1024
OMARCHY_LOCATION = Path(".local/state/omarchy/settings/weather.json")
MAX_LOCATION_BYTES = 4096
MAX_RESPONSE_BYTES = 128 * 1024
USER_AGENT = "omarchy-event-horizon (+https://github.com/thetxeagle/omarchy-event-horizon)"
CONDITIONS = {
    0: "clear",
    1: "partlyCloudy", 2: "partlyCloudy",
    3: "overcast",
    45: "fog", 48: "fog",
    51: "drizzle", 53: "drizzle", 55: "drizzle", 56: "drizzle", 57: "drizzle",
    61: "rain", 63: "rain", 65: "rain", 66: "rain", 67: "rain",
    71: "snow", 73: "snow", 75: "snow", 77: "snow",
    80: "rain", 81: "rain", 82: "rain", 85: "snow", 86: "snow",
    95: "thunderstorms", 96: "thunderstorms", 99: "thunderstorms",
}


# wttr.in uses WorldWeatherOnline condition codes.
WTTR_CODES = {
    "clear": (113,),
    "partlyCloudy": (116,),
    "overcast": (119, 122),
    "fog": (143, 248, 260),
    "drizzle": (176, 263, 266),
    "rain": (182, 185, 281, 284, 293, 296, 299, 302, 305, 308, 311, 314, 350, 353, 356, 359, 362, 365, 374, 377),
    "snow": (179, 227, 230, 317, 320, 323, 326, 329, 332, 335, 338, 368, 371),
    "thunderstorms": (200, 386, 389, 392, 395),
}
WTTR_CONDITIONS = {code: name for name, codes in WTTR_CODES.items() for code in codes}


def decode_object(data, limit):
    if len(data) > limit:
        return None
    try:
        record = json.loads(data)
    except (ValueError, RecursionError):
        return None
    return record if isinstance(record, dict) else None


def request_json(url):
    try:
        result = subprocess.run(
            ["curl", "--disable", "--fail", "--silent", "--max-time", "5",
             "--max-filesize", str(MAX_RESPONSE_BYTES), "--user-agent", USER_AGENT, url],
            capture_output=True, timeout=6, check=True,
        )
    except (OSError, subprocess.SubprocessError):
        return None
    return decode_object(result.stdout, MAX_RESPONSE_BYTES)


def location_coordinates(location):
    if not isinstance(location, dict):
        return None
    latitude = location.get("latitude")
    longitude = location.get("longitude")
    try:
        if isinstance(latitude, bool) or isinstance(longitude, bool):
            return None
        latitude, longitude = float(latitude), float(longitude)
    except (TypeError, ValueError, OverflowError):
        return None
    if -90 <= latitude <= 90 and -180 <= longitude <= 180:
        return latitude, longitude
    return None


def reading(temperature, condition, night, now):
    if type(temperature) not in (int, float) or not -100 <= temperature <= 80 or not condition:
        return None
    return {"temperatureC": temperature, "condition": condition, "night": night, "savedAt": now}


def open_meteo_snapshot(coordinates, now):
    query = urlencode({
        "latitude": coordinates[0],
        "longitude": coordinates[1],
        "current": "temperature_2m,weather_code,is_day",
        "temperature_unit": "celsius",
        "forecast_days": 1,
    })
    report = request_json("https://api.open-meteo.com/v1/forecast?" + query)
    current = report.get("current") if report else None
    if not isinstance(current, dict) or type(current.get("weather_code")) is not int:
        return None
    return reading(current.get("temperature_2m"), CONDITIONS.get(current["weather_code"]),
                   current.get("is_day") == 0, now)


def wttr_snapshot(query, now):
    report = request_json("https://wttr.in/" + query + "?format=j1")
    conditions = report.get("current_condition") if report else None
    if not isinstance(conditions, list) or not conditions or not isinstance(conditions[0], dict):
        return None
    current = conditions[0]
    try:
        if isinstance(current.get("temp_C"), bool) or isinstance(current.get("weatherCode"), bool):
            return None
        temperature = float(current["temp_C"])
        code = int(str(current["weatherCode"]))
    except (KeyError, TypeError, ValueError, OverflowError):
        return None
    return reading(temperature, WTTR_CONDITIONS.get(code), False, now)


def read_local_object(path, limit, missing=None):
    try:
        if not path.exists():
            return missing
        if path.is_file():
            with path.open("rb") as stream:
                return decode_object(stream.read(limit + 1), limit)
    except OSError:
        pass
    return None


def location_override(value):
    parts = value.split(",")
    if len(parts) == 2:
        try:
            latitude, longitude = map(float, parts)
        except (ValueError, OverflowError):
            pass
        else:
            return {"latitude": latitude, "longitude": longitude}
    return {"name": value}


def current_snapshot(location_file, now, override=""):
    location = (location_override(override) if override
                else read_local_object(location_file, MAX_LOCATION_BYTES, missing={}))
    if location is None:
        return None

    name = location.get("name", "")
    if not isinstance(name, str) or len(name) > 256:
        return None
    name = name.strip()
    coordinates = location_coordinates(location)
    if coordinates is None and not name:
        # Ignore invalid pins rather than report for a different place.
        if location.get("latitude") is not None or location.get("longitude") is not None:
            return None
        coordinates = location_coordinates(request_json("https://geo.omarchy.org/"))

    if coordinates is not None:
        snapshot = open_meteo_snapshot(coordinates, now)
        if snapshot is not None:
            return snapshot
        return wttr_snapshot(f"{coordinates[0]},{coordinates[1]}", now)
    return wttr_snapshot(quote(name, safe=""), now)


def configured_snapshot(settings_file, location_file, now):
    settings = read_local_object(settings_file, MAX_SETTINGS_BYTES)
    if not settings or settings.get("weatherEnabled") is not True:
        return None

    override = settings.get("weatherLocation", "")
    if not isinstance(override, str) or len(override) > 256:
        return None
    return current_snapshot(location_file, now, override.strip())


if __name__ == "__main__":
    home = Path.home()
    config_home = Path(os.environ.get("XDG_CONFIG_HOME") or (home / ".config"))
    print(json.dumps(configured_snapshot(config_home / PLUGIN_SETTINGS, home / OMARCHY_LOCATION, time.time())))
