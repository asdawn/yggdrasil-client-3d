"""Exercise Main.tscn and the real server on loopback. Saves are temporary unless --save or --serve is selected."""
import argparse
from pc_save import snapshot_save
import sys
import threading
import zipfile
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import tempfile

src = Path(__file__).resolve().parents[1] / "src"
core = src.parent if (src.parent / "bin").is_dir() else src.parents[2]/"yggdrasil/next"
win = os.name == "nt"
default_go = Path("C:/Program Files/Go/bin/go.exe") if win else Path.home()/".local/opt/go/bin/go"
go = os.getenv("GO_BIN") or shutil.which("go") or default_go
local_godot = src.parents[1]/"builds/toolchain/godot/Godot_v4.4.1-stable_win64_console.exe"
godot = os.getenv("GODOT_BIN") or shutil.which("godot") or (local_godot if win and local_godot.is_file() else "godot")


parser = argparse.ArgumentParser(description=__doc__)
checks = parser.add_mutually_exclusive_group()
checks.add_argument("--save", action="store_true", help="Continue a local PC beta save for this profession")
checks.add_argument("--serve", action="store_true", help="Build and run just the local account server on 127.0.0.1:54321")
checks.add_argument("--verify-save", action="store_true", help="Play, restart both processes and verify the same character in a temporary world")
checks.add_argument("--verify-duo", action="store_true", help="Run a warrior and mage in one party")
checks.add_argument("--verify-party", action="store_true", help="Run three connected Main scenes in one party")
checks.add_argument("--verify-vault", action="store_true", help="Unlock the waterworks and complete both bosses on a fresh warrior")
checks.add_argument("--verify", action="store_true", help="Run six headless end-to-end checks")
checks.add_argument("--verify-entrance", action="store_true", help="Check registration, hero creation, re-login and selection in a temporary world")
checks.add_argument("--verify-mouse", action="store_true", help="Play the account and field loop with mouse input in a temporary world")
parser.add_argument("--job", choices=["warrior", "mage", "archer"], help="Skip the account screens and use the legacy profession save")
args = parser.parse_args()
if args.serve:
    if args.job:
        parser.error("--serve uses the account world, omit --job")
    args.save = True
    print("Building Next server...", flush=True)
manual = args.verify_mouse or args.verify_entrance or (args.job is None and not any(
    [args.verify, args.verify_duo, args.verify_party, args.verify_save, args.verify_vault]))


def run_client(kit, resume=False):
    home = scratch / (str(kit) + ("-back" if resume else ""))
    home.mkdir()
    env = dict(os.environ, HOME=str(home), XDG_DATA_HOME=str(home/"data"),
               XDG_CONFIG_HOME=str(home/"config"), XDG_CACHE_HOME=str(home/"cache"))
    if args.save or args.verify_save:
        env["XDG_DATA_HOME"] = str(base / "display")
    if manual:
        command = [godot, "--path", src/"client"]
        if args.verify_mouse or args.verify_entrance:
            command.extend(["--headless", "--script", "res://tests/entrance.gd"])
        command.extend(["--", "--server=" + addr])
        if args.verify_mouse:
            command.append("--mouse")
        if not args.verify_entrance and not args.verify_mouse:
            return subprocess.run(command, env=env).returncode == 0
        if resume:
            command.append("--resume")
        run = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", env=env, timeout=130 if args.verify_mouse else 40)
        log = run.stdout + run.stderr
        print(log, flush=True)
        return run.returncode == 0 and (not args.verify_mouse or "Mouse PASS" in log) and "Entrance PASS" in log and "ERROR:" not in log
    command = [godot, "--path", src/"client", "--script", "res://lab/local_expedition.gd",
               "--", addr, str(kit)]
    if args.verify_party or args.verify_duo:
        command = [godot, "--headless", "--path", src/"client", "--script",
                   "res://lab/party_expedition.gd", "--", addr]
        if args.verify_duo:
            command.append("--duo")
        run = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", env=env, timeout=70)
        log = run.stdout + run.stderr
        print(log, flush=True)
        return run.returncode == 0 and "Party PASS" in log and "ERROR:" not in log
    if args.save or args.verify_save:
        env["LION_LOCAL_KEY"] = login_key
        if resume:
            command.append("--verify-resume" if args.verify_save else "--resume")
        elif args.verify_save:
            command.append("--verify-new")
        if args.verify_save:
            command.insert(1, "--headless")
            run = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", env=env, timeout=160)
            log = run.stdout + run.stderr
            print(log, flush=True)
            marker = "Resume PASS" if resume else "Online PASS"
            return run.returncode == 0 and marker in log and "ERROR:" not in log
    if not args.verify and not args.verify_vault:
        return subprocess.run(command, env=env).returncode == 0
    command.insert(1, "--headless")
    run = subprocess.run(command + ["--verify-vault" if args.verify_vault else "--verify"], capture_output=True, text=True, encoding="utf-8",
                         env=env, timeout=160)
    log = run.stdout + run.stderr
    print(log, flush=True)
    return run.returncode == 0 and "Online PASS" in log and "ERROR:" not in log


with tempfile.TemporaryDirectory(prefix="lion-road-") as tmp:
    scratch = Path(tmp)
    if (core / "src/server/go.mod").is_file():
        binary = scratch / ("next-server.exe" if win else "next-server")
        subprocess.run([go, "build", "-mod=readonly", "-o", binary, "./cmd/next-server"],
                       cwd=core/"src/server", check=True)
    else:
        binary = src.parent / "bin" / "next-server"
        if not binary.is_file():
            raise SystemExit("Missing next-server. Extract the entire PC beta archive.")
    base = scratch
    if args.save:
        data = os.environ.get("XDG_DATA_HOME") or Path.home()/".local"/"share"
        base = Path(data)/"yggdrasil"/"pc-beta"/(args.job or "accounts")
        base.mkdir(mode=0o700, parents=True, exist_ok=True)
        print(f"PC beta save {base}", flush=True)
    world = base / "world"
    login_key = ""
    if (args.save and not manual) or args.verify_save:
        key = base/"local.key"
        if not key.exists() and not world.exists():
            with key.open("x", encoding="ascii") as f:
                key.chmod(0o600)
                f.write(secrets.token_hex(12))
        if not key.is_file():
            raise SystemExit("Missing local.key. Restore the key from this PC beta save.")
        login_key = key.read_text(encoding="ascii").strip()
        if not re.fullmatch(r"[0-9a-f]{24}", login_key):
            raise SystemExit("Missing or invalid local.key. Keep the key and world directory together.")
    for _ in range(2 if args.verify_save or args.verify_entrance else 1):
        existing = (world/"next.root").is_file()
        if world.exists() and not existing:
            raise SystemExit("Missing next.root. Restore the complete PC beta save before continuing.")
        if existing and not (world/"world.sqlite").is_file():
            raise SystemExit("Missing world.sqlite. Restore the complete PC beta save before continuing.")
        if existing:
            snapshot_save(base, include_key=not manual)
            if args.verify_save or args.verify_entrance:
                restored = scratch / "restored"
                with zipfile.ZipFile(base/"before-start.zip") as snapshot:
                    snapshot.extractall(restored)
                if args.verify_save and (restored/"local.key").read_bytes() != key.read_bytes():
                    raise SystemExit("Restored key mismatch")
                world = restored / "world"
                print("Restarting from the checked backup", flush=True)
        server_args = [binary, "-savedb", world, "-listen", "127.0.0.1:54321" if args.serve else "127.0.0.1:0"]
        if not existing:
            server_args.append("-init")
        with subprocess.Popen(server_args, cwd=core, stderr=subprocess.PIPE, text=True, encoding="utf-8") as server:
            log_thread = None
            try:
                line = server.stderr.readline()
                match = re.search(r"127\.0\.0\.1:\d+", line)
                if not match or (args.serve and "听=" not in line):
                    if args.serve and sys.stdin.isatty():
                        print(line, file=sys.stderr)
                        input("Server unavailable. Check for an open game server. Press Enter to exit.")
                        raise SystemExit(1)
                    raise RuntimeError(line)
                addr = match[0]
                # Drain diagnostics during long sessions even if the game
                # produces more log data than an OS pipe can hold.
                log_thread = threading.Thread(target=shutil.copyfileobj,
                                              args=(server.stderr, sys.stderr, 1024), daemon=True)
                log_thread.start()
                if args.serve:
                    print(f"Server ready on {addr}. Start the Next client. Ctrl+C to stop.", flush=True)
                    try:
                        raise SystemExit(server.wait())
                    except KeyboardInterrupt:
                        pass
                elif args.verify:
                    with ThreadPoolExecutor(max_workers=3) as pool:
                        results = list(pool.map(run_client, [3, 5, 1, 4, 6, 2]))
                        if not all(results):
                            raise SystemExit(1)
                else:
                    job = "warrior" if args.verify_save or args.verify_vault else args.job or "warrior"
                    if not run_client({"warrior": 3, "mage": 5, "archer": 1}[job], existing):
                        raise SystemExit(1)
            finally:
                server.terminate()
                try:
                    server.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    server.kill()
                    server.wait()
                if log_thread is not None:
                    log_thread.join()
