import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlparse

from weather_snapshot import MAX_LOCATION_BYTES, configured_snapshot, current_snapshot


class WeatherSnapshotTests(unittest.TestCase):
    now = 1800000000
    open_meteo = {"current": {"temperature_2m": 5.5, "weather_code": 71, "is_day": 0}}
    wttr = {"current_condition": [{"temp_C": "13", "weatherCode": "119"}]}

    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.location = Path(directory.name) / "weather.json"
        self.settings = Path(directory.name) / "event-horizon.json"
        self.request = self.enterContext(patch("weather_snapshot.request_json"))

    def snapshot(self):
        return current_snapshot(self.location, self.now)

    def test_uses_coordinates_from_the_stock_location_setting(self):
        self.location.write_text('{"name":"Example","latitude":"40.5","longitude":-74.5,"country":"US"}')
        self.request.return_value = self.open_meteo

        self.assertEqual(self.snapshot(), {
            "temperatureC": 5.5, "condition": "snow", "night": True, "savedAt": self.now,
        })
        self.request.assert_called_once()
        request = urlparse(self.request.call_args.args[0])
        self.assertEqual((request.scheme, request.netloc, request.path),
                         ("https", "api.open-meteo.com", "/v1/forecast"))
        self.assertEqual(parse_qs(request.query)["latitude"], ["40.5"])
        self.assertEqual(parse_qs(request.query)["longitude"], ["-74.5"])

    def test_automatic_location_uses_omarchy_lookup(self):
        self.request.side_effect = [{"latitude": 47.5, "longitude": -122.5}, self.open_meteo]

        self.assertEqual(self.snapshot()["condition"], "snow")
        self.assertEqual(self.request.call_args_list[0].args, ("https://geo.omarchy.org/",))
        self.assertEqual(parse_qs(urlparse(self.request.call_args.args[0]).query)["latitude"], ["47.5"])

    def test_automatic_location_uses_wttr_own_lookup_when_geolocation_fails(self):
        self.request.side_effect = [None, self.wttr]
        self.assertEqual(self.snapshot()["condition"], "overcast")
        self.assertEqual(self.request.call_args.args, ("https://wttr.in/?format=j1",))

    def test_uses_same_pinned_location_when_primary_provider_fails(self):
        self.location.write_text('{"latitude":40.5,"longitude":-74.5}')
        self.request.side_effect = [None, self.wttr]

        self.assertEqual(self.snapshot()["temperatureC"], 13)
        self.assertEqual(self.request.call_args.args, ("https://wttr.in/40.5,-74.5?format=j1",))

    def test_name_only_locations_are_encoded_without_changing_the_destination(self):
        self.location.write_text(json.dumps({"name": "Example /?place=Town"}))
        self.request.return_value = self.wttr
        self.assertEqual(self.snapshot()["condition"], "overcast")
        self.request.assert_called_once_with("https://wttr.in/Example%20%2F%3Fplace%3DTown?format=j1")

    def test_invalid_settings_do_not_send_requests(self):
        for invalid in ("not json", " " * (MAX_LOCATION_BYTES + 1), '{"latitude":91,"longitude":-74}'):
            with self.subTest(invalid=invalid[:64]):
                self.location.write_text(invalid)
                self.assertIsNone(self.snapshot())
                self.request.assert_not_called()

    def test_missing_or_unrecognized_conditions_hide_weather(self):
        self.location.write_text('{"latitude":40.5,"longitude":-74.5}')
        self.request.side_effect = [
            {"current": {"temperature_2m": 20, "weather_code": []}},
            {"current_condition": [{"temp_C": "13", "weatherCode": "unknown"}]},
        ]
        self.assertIsNone(self.snapshot())

    def test_missing_or_non_explicit_consent_does_not_contact_providers(self):
        for settings in (None, "invalid JSON", "{}", '{"weatherEnabled":false}',
                         '{"weatherEnabled":"true"}', '{"weatherEnabled":1}'):
            with self.subTest(settings=settings):
                if settings is not None:
                    self.settings.write_text(settings)
                self.assertIsNone(configured_snapshot(self.settings, self.location, self.now))
                self.request.assert_not_called()

    def test_enabled_weather_uses_saved_omarchy_location_when_override_is_blank(self):
        self.settings.write_text('{"weatherEnabled":true,"weatherLocation":""}')
        self.location.write_text('{"latitude":40.5,"longitude":-74.5}')
        self.request.return_value = self.open_meteo

        self.assertEqual(configured_snapshot(self.settings, self.location, self.now)["condition"], "snow")
        query = parse_qs(urlparse(self.request.call_args.args[0]).query)
        self.assertEqual(query["latitude"], ["40.5"])

    def test_enabled_weather_respects_an_independent_city_override(self):
        self.settings.write_text('{"weatherEnabled":true,"weatherLocation":"  Paris, France  "}')
        self.location.write_text('{"latitude":40.5,"longitude":-74.5}')
        self.request.return_value = self.wttr

        self.assertEqual(configured_snapshot(self.settings, self.location, self.now)["condition"], "overcast")
        self.request.assert_called_once_with("https://wttr.in/Paris%2C%20France?format=j1")

    def test_enabled_weather_accepts_coordinates_and_rejects_out_of_range_overrides(self):
        self.settings.write_text('{"weatherEnabled":true,"weatherLocation":"48.85, 2.35"}')
        self.request.return_value = self.open_meteo
        self.assertEqual(configured_snapshot(self.settings, self.location, self.now)["temperatureC"], 5.5)
        query = parse_qs(urlparse(self.request.call_args.args[0]).query)
        self.assertEqual((query["latitude"], query["longitude"]), (["48.85"], ["2.35"]))

        self.request.reset_mock()
        self.settings.write_text('{"weatherEnabled":true,"weatherLocation":"91, 2.35"}')
        self.assertIsNone(configured_snapshot(self.settings, self.location, self.now))
        self.request.assert_not_called()


if __name__ == "__main__":
    unittest.main()
