"""Pre-launch backup shared by the two PC launchers."""
from contextlib import closing
from pathlib import Path
import sqlite3
import tempfile
import zipfile


def snapshot_save(base, *, include_key=False):
    # A raw file copy can lose WAL transactions. Stage a complete, checked
    # SQLite image before swapping the single local restore point.
    world = base / "world"
    if not (world / "next.root").is_file() or not (world / "world.sqlite").is_file():
        raise SystemExit("Incomplete PC save. Restore the world directory before continuing.")
    if (world / "next.root").read_text().strip() != "next":
        raise SystemExit("Wrong save world. The previous backup is unchanged.")
    with tempfile.TemporaryDirectory(prefix=".restore-", dir=base) as temp:
        copy = Path(temp) / "world.sqlite"
        uri = (world / "world.sqlite").resolve().as_uri() + "?mode=ro"
        with closing(sqlite3.connect(uri, uri=True)) as source, closing(sqlite3.connect(copy)) as dest:
            source.backup(dest)
            if dest.execute("PRAGMA quick_check").fetchall() != [("ok",)]:
                raise SystemExit("Save check failed. The previous backup is unchanged.")
            if not dest.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name='roster'").fetchone():
                raise SystemExit("Missing character table. The previous backup is unchanged.")
        archive = Path(temp) / "before-start.zip"
        with zipfile.ZipFile(archive, "x", compression=zipfile.ZIP_DEFLATED) as z:
            z.write(copy, "world/world.sqlite")
            z.write(world / "next.root", "world/next.root")
            if include_key:
                z.write(base / "local.key", "local.key")
        archive.chmod(0o600)
        archive.replace(base / archive.name)
