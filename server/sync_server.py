#!/usr/bin/env python3
import hashlib
import json
import os
import re
import sqlite3
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


DEFAULT_SNAPSHOT = {
    "decks": [],
    "cards": [],
    "review_logs": [],
    "attempts": [],
    "progress_by_lesson_id": {},
    "study_options": {
        "daily_new_limit": 20,
        "daily_review_limit": 100,
        "learning_again_minutes": 10,
        "relearning_again_minutes": 10,
        "updated_at": "1970-01-01T00:00:00Z",
    },
    "tombstones": [],
    "word_knowledge": {},
}

ENV_KEY_PATTERN = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


def load_env_file(path: Path) -> None:
    if not path.exists():
        return

    for line_number, raw_line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        if "=" not in line:
            raise ValueError(f"Invalid .env entry at {path}:{line_number}")

        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip()
        if not ENV_KEY_PATTERN.fullmatch(key):
            raise ValueError(f"Invalid .env key at {path}:{line_number}: {key}")
        if len(value) >= 2 and value[0] == value[-1] and value[0] in {"'", '"'}:
            value = value[1:-1]

        os.environ.setdefault(key, value)


class SnapshotStore:
    def __init__(self, path: str):
        self.path = Path(path)
        self.path.parent.mkdir(parents=True, exist_ok=True)
        with sqlite3.connect(self.path) as db:
            db.execute(
                """
                CREATE TABLE IF NOT EXISTS snapshots (
                    user_id TEXT PRIMARY KEY,
                    payload TEXT NOT NULL,
                    updated_at REAL NOT NULL
                )
                """
            )

    def load(self, user_id: str) -> dict:
        with sqlite3.connect(self.path) as db:
            row = db.execute("SELECT payload FROM snapshots WHERE user_id = ?", (user_id,)).fetchone()
        if row is None:
            return DEFAULT_SNAPSHOT
        return json.loads(row[0])

    def save(self, user_id: str, payload: dict) -> None:
        encoded = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
        with sqlite3.connect(self.path) as db:
            db.execute(
                """
                INSERT INTO snapshots (user_id, payload, updated_at)
                VALUES (?, ?, ?)
                ON CONFLICT(user_id) DO UPDATE SET
                    payload = excluded.payload,
                    updated_at = excluded.updated_at
                """,
                (user_id, encoded, time.time()),
            )


class SyncHandler(BaseHTTPRequestHandler):
    server_version = "LingographSync/1.0"

    def do_GET(self):
        if self.path != "/api/sync/snapshot":
            self.send_error(404)
            return
        user_id = self.authorized_user_id()
        if user_id is None:
            return
        self.send_json(self.server.store.load(user_id))

    def do_PUT(self):
        if self.path != "/api/sync/snapshot":
            self.send_error(404)
            return
        user_id = self.authorized_user_id()
        if user_id is None:
            return
        content_length = int(self.headers.get("Content-Length", "0"))
        try:
            payload = json.loads(self.rfile.read(content_length))
        except json.JSONDecodeError:
            self.send_error(400, "Invalid JSON")
            return
        self.server.store.save(user_id, payload)
        self.send_json({"ok": True})

    def authorized_user_id(self):
        expected_token = os.environ.get("LINGOGRAPH_SYNC_TOKEN", "")
        if not expected_token:
            self.send_error(500, "LINGOGRAPH_SYNC_TOKEN is not set")
            return None
        header = self.headers.get("Authorization", "")
        prefix = "Bearer "
        if not header.startswith(prefix) or header[len(prefix):] != expected_token:
            self.send_error(401, "Unauthorized")
            return None
        return hashlib.sha256(expected_token.encode("utf-8")).hexdigest()

    def send_json(self, payload, status=200):
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


class SyncServer(ThreadingHTTPServer):
    def __init__(self, server_address, handler_class, store):
        super().__init__(server_address, handler_class)
        self.store = store


def main():
    load_env_file(Path(__file__).resolve().parent / ".env")
    host = os.environ.get("LINGOGRAPH_SYNC_HOST", "127.0.0.1")
    port = int(os.environ.get("LINGOGRAPH_SYNC_PORT", "8080"))
    db_path = os.environ.get("LINGOGRAPH_SYNC_DB", "data/lingograph_sync.sqlite3")
    store = SnapshotStore(db_path)
    server = SyncServer((host, port), SyncHandler, store)
    print(f"Lingograph sync server listening on http://{host}:{port}")
    server.serve_forever()


if __name__ == "__main__":
    main()
