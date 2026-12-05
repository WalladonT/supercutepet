"""Loopback-only balance editor. Python stdlib; Godot is the authoritative validator."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data"
WEB = Path(__file__).resolve().parent
EDITABLE = ("pets", "seals", "relics", "relic_rewards", "abilities", "balance", "shop")
NAMES = EDITABLE + ("ghosts", "triggers", "effects")
TOKEN = secrets.token_urlsafe(32)
MUTEX = threading.Lock()
GODOT = ""


def safe_data(relative):
    path = DATA / relative
    if not path.resolve().is_relative_to(DATA.resolve()):
        raise ValueError("Data path escapes project data directory")
    return path


def read_bundle():
    return {name: json.loads(safe_data(name + ".json").read_text(encoding="utf-8")) for name in NAMES}


def revision(bundle):
    return hashlib.sha256(json.dumps(bundle, sort_keys=True, ensure_ascii=False).encode()).hexdigest()


def disk_state():
    """Keep recovery available even when an external edit breaks JSON syntax."""
    try:
        bundle = read_bundle()
        return bundle, revision(bundle), False
    except (ValueError, OSError):
        bundle = json.loads(safe_data(".backups/last-valid.json").read_text(encoding="utf-8"))
        digest = hashlib.sha256()
        for name in NAMES:
            path = safe_data(name + ".json")
            digest.update(name.encode())
            digest.update(path.read_bytes() if path.exists() else b"MISSING")
        return bundle, "damaged-" + digest.hexdigest(), True


def assets():
    return sorted("res://" + p.relative_to(ROOT).as_posix() for p in (ROOT / "assets").rglob("*.png") if p.resolve().is_relative_to((ROOT / "assets").resolve()))


def validate(bundle, preview_id=None):
    work = safe_data(".work")
    work.mkdir(exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", suffix=".json", dir=work, encoding="utf-8", delete=False) as f:
        json.dump(bundle, f, ensure_ascii=False)
        candidate = Path(f.name)
    env = os.environ.copy()
    env["APPDATA"] = env["LOCALAPPDATA"] = str(work)
    try:
        command = [GODOT, "--headless", "--path", str(ROOT), "--script", "res://scripts/data/validate_bundle.gd", "--", str(candidate)]
        if preview_id is not None:
            if not isinstance(preview_id, str) or len(preview_id) > 80: raise ValueError("Invalid preview ability ID")
            command.append(preview_id)
        result = subprocess.run(command, cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=30)
        for line in result.stdout.splitlines():
            if line.startswith("VALIDATION_RESULT:"):
                answer = json.loads(line.split(":", 1)[1])
                if result.returncode not in (0, 1): raise ValueError("Validator process failed")
                return answer
        raise ValueError("Godot validator failed: " + (result.stderr or result.stdout)[-3000:])
    finally:
        candidate.unlink(missing_ok=True)


def atomic_json(path, value):
    path = safe_data(path.relative_to(DATA))
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(path.suffix + ".tmp")
    with temp.open("w", encoding="utf-8", newline="\n") as f:
        json.dump(value, f, ensure_ascii=False, indent=2)
        f.write("\n")
        f.flush()
        os.fsync(f.fileno())
    os.replace(temp, path)


def commit(bundle, restore=False):
    current, current_revision, damaged = disk_state()
    if damaged and not restore:
        raise ValueError("Invalid JSON on disk. Restore the last valid version first.")
    if not restore and safe_data(".write-lock").exists():
        raise ValueError("Interrupted transaction detected. Restore the last valid version first.")
    check = validate(bundle)
    if check["errors"]: return check
    previous = validate(current)
    if not restore and not previous["errors"]:
        atomic_json(safe_data(".backups/last-valid.json"), current)
    # Repository refuses to load while this marker exists. Crash recovery never reads a mixed bundle.
    atomic_json(safe_data(".write-lock"), {"previous_revision": current_revision})
    try:
        for name in EDITABLE:
            atomic_json(safe_data(name + ".json"), bundle[name])
    except Exception:
        # Keep the marker if rollback itself fails; never expose a mixed configuration.
        for name in EDITABLE:
            atomic_json(safe_data(name + ".json"), current[name])
        safe_data(".write-lock").unlink(missing_ok=True)
        raise
    safe_data(".write-lock").unlink(missing_ok=True)
    return {**check, "revision": revision(read_bundle()), "saved": True}


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def send(self, code, data, mime="application/json"):
        body = json.dumps(data, ensure_ascii=False).encode() if mime == "application/json" else data
        self.send_response(code)
        self.send_header("Content-Type", mime + ("; charset=utf-8" if mime.startswith("text/") or mime == "application/json" else ""))
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Content-Security-Policy", "default-src 'self'; img-src 'self' blob:; style-src 'self'; script-src 'self'; connect-src 'self'; frame-ancestors 'none'")
        self.end_headers()
        self.wfile.write(body)

    def allowed_host(self):
        port = self.server.server_address[1]
        return self.headers.get("Host") in (f"127.0.0.1:{port}", f"localhost:{port}")

    def do_GET(self):
        if not self.allowed_host(): return self.send(403, {"error": "Loopback Host required"})
        try:
            path = unquote(urlsplit(self.path).path)
            if path == "/api/data":
                with MUTEX:
                    bundle, current_revision, damaged = disk_state()
                    return self.send(200, {"bundle": bundle, "revision": current_revision, "token": TOKEN, "assets": assets(), "interrupted": damaged or safe_data(".write-lock").exists(), "schemas": {p.stem.split(".")[0]: json.loads(p.read_text()) for p in (DATA / "schemas").glob("*.schema.json")}})
            if path.startswith("/assets/"):
                asset = (ROOT / path.lstrip("/")).resolve()
                if not asset.is_relative_to((ROOT / "assets").resolve()) or asset.suffix.lower() != ".png": return self.send(403, {"error": "Invalid asset path"})
                return self.send(200, asset.read_bytes(), "image/png")
            names = {"/": "index.html", "/index.html": "index.html", "/app.js": "app.js", "/style.css": "style.css"}
            if path not in names: return self.send(404, {"error": "Not found"})
            filename = names[path]
            mime = {"html": "text/html", "js": "text/javascript", "css": "text/css"}[filename.rsplit(".", 1)[1]]
            return self.send(200, (WEB / filename).read_bytes(), mime)
        except (ValueError, OSError) as error:
            return self.send(400, {"error": str(error)})

    def do_POST(self):
        origin = self.headers.get("Origin")
        allowed_origins = {f"http://127.0.0.1:{self.server.server_address[1]}", f"http://localhost:{self.server.server_address[1]}"}
        try:
            length = int(self.headers.get("Content-Length", 0))
            if length < 0 or length > 5_000_000: raise ValueError("Request too large")
            # Drain bounded request bytes before replying: unread bytes can cause
            # Windows to reset the connection and discard an otherwise valid 403.
            self.connection.settimeout(5)
            raw_body = self.rfile.read(length)
            if not self.allowed_host() or (origin and origin not in allowed_origins) or self.headers.get("X-Editor-Token") != TOKEN:
                return self.send(403, {"error": "Same-origin editor token required"})
            body = json.loads(raw_body)
            with MUTEX:
                current, current_revision, damaged = disk_state()
                if self.path == "/api/restore":
                    if body.get("revision") != current_revision: return self.send(409, {"error": "Data changed on disk. Reload before restoring."})
                    bundle = json.loads(safe_data(".backups/last-valid.json").read_text(encoding="utf-8"))
                    return self.send(200, commit(bundle, restore=True))
                if self.path not in ("/api/validate", "/api/save", "/api/preview"): return self.send(404, {"error": "Unknown operation"})
                if damaged: raise ValueError("Invalid JSON on disk. Restore the last valid version first.")
                bundle = body.get("bundle")
                if not isinstance(bundle, dict) or set(bundle) != set(NAMES): raise ValueError("Complete balance bundle required")
                for name in set(NAMES) - set(EDITABLE):
                    if bundle[name] != current[name]: raise ValueError(name + " is implementation-owned, read-only metadata")
                if self.path == "/api/validate": return self.send(200, validate(bundle))
                if self.path == "/api/preview": return self.send(200, validate(bundle, body.get("ability_id")))
                if body.get("revision") != revision(current): return self.send(409, {"error": "Data changed on disk. Reload or export your draft before saving."})
                return self.send(200, commit(bundle))
        except (ValueError, OSError, subprocess.TimeoutExpired) as error:
            return self.send(400, {"error": str(error)})


def main():
    global GODOT
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--godot", default=os.environ.get("GODOT_EXE", r"E:\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64_console.exe"))
    args = parser.parse_args()
    GODOT = args.godot if Path(args.godot).is_file() else shutil.which(args.godot)
    if not GODOT: parser.error("Godot executable not found; supply --godot PATH")
    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    print(f"Super Cute Pet Balance Editor: http://127.0.0.1:{args.port}", flush=True)
    try: server.serve_forever()
    except KeyboardInterrupt: pass
    finally: server.server_close()


if __name__ == "__main__":
    main()
