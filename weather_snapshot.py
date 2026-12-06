"""Read current conditions from Daily Hub's local weather cache."""

import json
import os
from pathlib import Path
import time


MAX_AGE = 45 * 60
MAX_REPORT_BYTES = 2 * 1024 * 1024
OMARCHY_LOCATION = Path(".local/state/omarchy/settings/weather.json")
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


def read_object(path, limit):
    try:
        if path.exists() and not path.is_file():
            return None
        with path.open("rb") as stream:
            data = stream.read(limit + 1)
        if len(data) <= limit:
            record = json.loads(data)
            return record if isinstance(record, dict) else None
    except (OSError, ValueError, RecursionError):
        pass
    return None


def current_snapshot(cache_dir, location_file, now):
    # Daily Hub writes one atomic cache file per location and keeps at most 16.
    pin = None
    if location_file.exists():
        location = read_object(location_file, 4096)
        if location is None:
            return None
        if any(key in location for key in ("name", "latitude", "longitude")):
            try:
                pin = [float(location["latitude"]), float(location["longitude"])]
            except (KeyError, OverflowError, TypeError, ValueError):
                return None
            if not (-90 <= pin[0] <= 90 and -180 <= pin[1] <= 180):
                return None

    latest = None
    try:
        for path in cache_dir.glob("*.json"):
            record = read_object(path, MAX_REPORT_BYTES)
            if record is None or (pin is not None and record.get("coordinates") != pin):
                continue
            saved_at = record.get("saved_at")
            if type(saved_at) not in (int, float) or not now - MAX_AGE <= saved_at <= now:
                continue
            if latest is not None and saved_at <= latest["savedAt"]:
                continue
            report = record.get("report")
            current = report.get("current") if isinstance(report, dict) else None
            if not isinstance(current, dict):
                continue
            temp = current.get("temperature_2m")
            code = current.get("weather_code")
            if type(temp) not in (int, float) or not -100 <= temp <= 80:
                continue
            if type(code) is not int or code not in CONDITIONS:
                continue
            latest = {
                "temperatureC": temp,
                "condition": CONDITIONS[code],
                "night": current.get("is_day") == 0,
                "savedAt": saved_at,
            }
    except OSError:
        return latest
    return latest


if __name__ == "__main__":
    cache_home = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
    cache = cache_home / "omarchy/daily-hub/weather"
    print(json.dumps(current_snapshot(cache, Path.home() / OMARCHY_LOCATION, time.time())))
