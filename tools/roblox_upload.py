"""Upload Bug Wars models to Roblox as Model assets via the Open Cloud Assets API.

POST https://apis.roblox.com/assets/v1/assets  (multipart: request JSON + fileContent)
then poll GET https://apis.roblox.com/assets/v1/operations/{id} until done -> response.assetId.

The API key is read from ROBLOX_API_KEY. In the Claude cloud environment the network proxy
injects the real key into the x-api-key header, so the variable only needs a placeholder there.

Usage: python roblox_upload.py <userId> <manifest_out.json> <file> [<file> ...]
Already-uploaded files (same name in the manifest) are skipped, so the script can be re-run.
"""
import json, os, sys, time, mimetypes, uuid, urllib.request, urllib.error

API = "https://apis.roblox.com/assets/v1"
TYPES = {".glb": "model/gltf-binary", ".gltf": "model/gltf+json", ".fbx": "model/fbx", ".rbxm": "model/x-rbxm"}
KEY = os.environ.get("ROBLOX_API_KEY", "proxy-injected")


def _req(method, url, body=None, headers=None):
    h = {"x-api-key": KEY}
    h.update(headers or {})
    r = urllib.request.Request(url, data=body, method=method, headers=h)
    try:
        with urllib.request.urlopen(r, timeout=180) as resp:
            return resp.status, json.loads(resp.read() or b"{}")
    except urllib.error.HTTPError as e:
        return e.code, {"error": e.read().decode(errors="replace")[:500]}


def upload(path, user_id, display, description):
    ext = os.path.splitext(path)[1].lower()
    ctype = TYPES[ext]
    meta = {"assetType": "Model", "displayName": display[:50], "description": description[:1000],
            "creationContext": {"creator": {"userId": str(user_id)}}}
    b = uuid.uuid4().hex
    parts = [
        f"--{b}\r\nContent-Disposition: form-data; name=\"request\"\r\nContent-Type: application/json\r\n\r\n".encode() + json.dumps(meta).encode() + b"\r\n",
        f"--{b}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{os.path.basename(path)}\"\r\nContent-Type: {ctype}\r\n\r\n".encode()
        + open(path, "rb").read() + b"\r\n",
        f"--{b}--\r\n".encode(),
    ]
    status, res = _req("POST", f"{API}/assets", b"".join(parts), {"Content-Type": f"multipart/form-data; boundary={b}"})
    if status >= 300:
        return None, f"HTTP {status}: {res}"
    op = res.get("path") or res.get("operationId")
    op_id = op.split("/")[-1] if op else None
    for _ in range(60):
        if res.get("done"):
            break
        time.sleep(3)
        status, res = _req("GET", f"{API}/operations/{op_id}")
        if status >= 300:
            return None, f"poll HTTP {status}: {res}"
    resp = res.get("response") or {}
    aid = resp.get("assetId")
    return (aid, None) if aid else (None, f"operation not finished or failed: {json.dumps(res)[:400]}")


def main():
    user_id, manifest_path, files = sys.argv[1], sys.argv[2], sys.argv[3:]
    manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else {}
    for f in files:
        name = os.path.splitext(os.path.basename(f))[0]
        if manifest.get(name, {}).get("assetId"):
            print(f"skip {name} (asset {manifest[name]['assetId']})")
            continue
        size = os.path.getsize(f) / 1e6
        if size > 20:
            print(f"SKIP {name}: {size:.1f} MB is over Roblox's 20 MB upload limit")
            manifest[name] = {"file": os.path.basename(f), "error": "over 20 MB"}
            continue
        aid, err = upload(f, user_id, f"BugWars {name}", "Bug Wars: Extermination Contract asset (generated in Blender).")
        manifest[name] = {"file": os.path.basename(f), "assetId": aid, "error": err}
        print(f"{name}: {'asset ' + str(aid) if aid else 'FAILED ' + str(err)}")
        json.dump(manifest, open(manifest_path, "w"), indent=1)
        time.sleep(1)
    json.dump(manifest, open(manifest_path, "w"), indent=1)


if __name__ == "__main__":
    main()
