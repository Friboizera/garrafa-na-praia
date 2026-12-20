"""Generate optional Meshy GLBs from local reference PNGs. Python 3, no dependencies."""
import argparse
import base64
import json
import os
from pathlib import Path
import shutil
import sys
import time
import urllib.error
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
REFERENCES = ROOT / "assets/meshy/references"
STAGING = ROOT / "assets/meshy/generated"
MODELS = ROOT / "assets/models/meshy"
API = "https://api.meshy.ai/openapi/v2"
PROMPTS = {
    "bottle_still": "Clear PET still water bottle, subtle pale blue water, glossy turquoise cap, coral pink wrap label with a simple cream droplet icon, realistic molded plastic ridges, no text.",
    "bottle_sparkling": "Clear PET sparkling water bottle, tiny carbonation bubbles, glossy orange cap, turquoise and golden yellow wrap label with cream bubble icons, realistic molded plastic ridges, no text.",
    "palm": "Tropical coconut palm, curved fibrous brown ringed trunk, layered green pinnate fronds with individual leaflets, a few green coconuts, natural weathered bark.",
    "shell": "Natural peach and ivory scallop shell, fine radial ribs, subtle pearlescent ridges and weathered edges, realistic beach collectible.",
    "starfish": "Natural orange coral starfish, five tapered arms, fine raised granular surface and warm subtle variations, realistic marine texture.",
    "driftwood": "Sun bleached coastal driftwood branch, pale warm brown, rough fibrous wood grain, irregular weathered edges and small branches.",
    "sea_glass": "Small rounded translucent sea glass pebble, muted turquoise green, softly frosted worn edges, subtle glossy highlights.",
}


def request_json(url, key, payload=None):
    headers = {"Authorization": "Bearer " + key, "Accept": "application/json"}
    data = None
    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=60) as response:
            return json.load(response)
    except urllib.error.HTTPError as exc:
        raise RuntimeError(f"Meshy HTTP {exc.code}: {exc.read().decode('utf-8', 'replace')[:500]}") from exc


def write_record(name, record):
    STAGING.mkdir(parents=True, exist_ok=True)
    path = STAGING / (name + ".task.json")
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(record, indent=2), encoding="utf-8")
    temp.replace(path)


def read_record(name):
    return json.loads((STAGING / (name + ".task.json")).read_text(encoding="utf-8"))


def wait_for_task(name, task_id, key):
    deadline = time.monotonic() + 1800
    while time.monotonic() < deadline:
        task = request_json(f"{API}/tasks/{task_id}", key)
        status = task.get("status", "UNKNOWN")
        print(f"{name} {status} {task.get('progress', '')}", flush=True)
        write_record(name, {"id": task_id, "status": status})
        if status == "SUCCEEDED":
            urls = task.get("model_urls") or (task.get("output") or {}).get("model_urls") or {}
            url = urls.get("glb")
            if not url:
                raise RuntimeError("Task succeeded but no GLB URL was returned.")
            # Signed download URL is fetched without the API credential.
            destination = STAGING / (name + ".glb")
            temp = destination.with_suffix(".part")
            with urllib.request.urlopen(url, timeout=120) as response, temp.open("wb") as output:
                shutil.copyfileobj(response, output)
            if temp.read_bytes()[:4] != b"glTF":
                temp.unlink()
                raise RuntimeError("Downloaded file is not a GLB.")
            temp.replace(destination)
            print(f"Downloaded {destination}")
            return
        if status in ("FAILED", "CANCELED", "CANCELLED"):
            raise RuntimeError(f"Task ended with status {status}.")
        time.sleep(5)
    raise RuntimeError("Polling timed out. Use resume to continue without creating another task.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("plan", help="Show assets and estimated credits, without network access")
    submit = sub.add_parser("submit", help="Create a paid Meshy task and download its GLB")
    submit.add_argument("name", choices=PROMPTS)
    submit.add_argument("--confirm-cost", action="store_true", help="Authorize spending Meshy credits")
    resume = sub.add_parser("resume", help="Resume a previously created task")
    resume.add_argument("name", choices=PROMPTS)
    install = sub.add_parser("install", help="Install a reviewed GLB for Godot")
    install.add_argument("name", choices=PROMPTS)
    install.add_argument("--replace", action="store_true")
    args = parser.parse_args()
    if args.command == "plan":
        for name in PROMPTS:
            print(f"{name}: {REFERENCES / (name + '.png')}")
        print("Estimate: 30 credits per standard textured model, 210 for all seven. Verify current Meshy pricing.")
        return
    if args.command == "install":
        source = STAGING / (args.name + ".glb")
        if not source.is_file():
            raise RuntimeError("No downloaded GLB in staging.")
        MODELS.mkdir(parents=True, exist_ok=True)
        destination = MODELS / source.name
        if destination.exists() and not args.replace:
            raise RuntimeError("Model already installed. Use --replace to overwrite it.")
        shutil.copyfile(source, destination)
        print(f"Installed {destination}. Open Godot to import it.")
        return
    key = os.environ.get("MESHY_API_KEY")
    if not key:
        raise RuntimeError("Set MESHY_API_KEY locally in your environment.")
    if args.command == "submit":
        if not args.confirm_cost:
            raise RuntimeError("Add --confirm-cost to authorize a paid task.")
        if (STAGING / (args.name + ".task.json")).exists():
            raise RuntimeError("A task record already exists. Use resume to avoid duplicate charges.")
        image = (REFERENCES / (args.name + ".png")).read_bytes()
        if len(image) > 20 * 1024 * 1024:
            raise RuntimeError("Reference image exceeds 20 MB.")
        payload = {
            "image_url": "data:image/png;base64," + base64.b64encode(image).decode("ascii"),
            "ai_model": "meshy-7.5",
            "geometry_resolution": "standard",
            "should_texture": True,
            "texture_model": "meshy-7",
            "enable_pbr": True,
            "texture_resolution": "2k",
            "texture_prompt": PROMPTS[args.name],
            "target_formats": ["glb"],
        }
        result = request_json(API + "/image-to-3d", key, payload)
        task_id = result.get("id") or result.get("result")
        if not isinstance(task_id, str) or not task_id:
            raise RuntimeError("Unexpected task response. Check the Meshy dashboard before retrying.")
        write_record(args.name, {"id": task_id, "status": "PENDING"})
        print(f"Created task {task_id}", flush=True)
    else:
        task_id = read_record(args.name)["id"]
    wait_for_task(args.name, task_id, key)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, urllib.error.URLError) as error:
        print(f"Error: {error}", file=sys.stderr)
        sys.exit(1)
