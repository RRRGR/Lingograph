import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from sync_server import load_env_file


class LoadEnvFileTests(unittest.TestCase):
    def test_loads_values_and_removes_matching_quotes(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / ".env"
            path.write_text(
                "PLAIN_VALUE=plain\nQUOTED_VALUE=\"quoted value\"\n",
                encoding="utf-8",
            )
            with patch.dict(os.environ, {}, clear=True):
                load_env_file(path)

                self.assertEqual(os.environ["PLAIN_VALUE"], "plain")
                self.assertEqual(os.environ["QUOTED_VALUE"], "quoted value")

    def test_existing_environment_value_takes_precedence(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / ".env"
            path.write_text("SYNC_VALUE=from-file\n", encoding="utf-8")
            with patch.dict(os.environ, {"SYNC_VALUE": "from-process"}, clear=True):
                load_env_file(path)

                self.assertEqual(os.environ["SYNC_VALUE"], "from-process")

    def test_rejects_invalid_entries(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / ".env"
            path.write_text("not-an-assignment\n", encoding="utf-8")

            with self.assertRaises(ValueError):
                load_env_file(path)


if __name__ == "__main__":
    unittest.main()
