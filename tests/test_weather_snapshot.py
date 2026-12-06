import json
from pathlib import Path
import tempfile
import unittest

from weather_snapshot import MAX_AGE, current_snapshot


class WeatherSnapshotTests(unittest.TestCase):
    now = 1800000000
    home_location = [40.5, -74.5]
    other_location = [47.5, -122.5]

    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.cache = self.root / "cache"
        self.cache.mkdir()
        self.location = self.root / "weather.json"

    def write_report(self, name, coordinates, age, temperature, code=2):
        record = {
            "coordinates": coordinates,
            "saved_at": self.now - age,
            "report": {
                "current": {"temperature_2m": temperature, "weather_code": code, "is_day": 0},
            },
        }
        (self.cache / (name + ".json")).write_text(json.dumps(record))

    def snapshot(self):
        return current_snapshot(self.cache, self.location, self.now)

    def test_automatic_location_reads_most_recent_valid_report(self):
        self.write_report("old", self.home_location, 200, 17)
        self.write_report("new", self.other_location, 10, 5, code=71)
        self.write_report("broken", self.home_location, 1, None)

        self.assertEqual(self.snapshot(), {
            "temperatureC": 5,
            "condition": "snow",
            "night": True,
            "savedAt": self.now - 10,
        })

    def test_pinned_location_never_falls_back_to_another_location(self):
        self.location.write_text(json.dumps({
            "name": "Home", "latitude": "40.5", "longitude": "-74.5",
        }))
        self.write_report("other", self.other_location, 10, 5)
        self.assertIsNone(self.snapshot())

        self.write_report("home", self.home_location, 200, 17)
        self.assertEqual(self.snapshot()["temperatureC"], 17)

    def test_missing_future_expired_or_malformed_report_hides_weather(self):
        self.assertIsNone(self.snapshot())
        self.write_report("future", self.home_location, -10, 20)
        self.write_report("expired", self.home_location, MAX_AGE + 1, 21)
        (self.cache / "corrupt.json").write_text("not json")
        self.assertIsNone(self.snapshot())

    def test_named_location_without_coordinates_does_not_show_an_unrelated_report(self):
        self.location.write_text('{"name":"Home"}')
        self.write_report("other", self.other_location, 10, 5)
        self.assertIsNone(self.snapshot())
