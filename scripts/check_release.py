"""Audit the distributable files, binary archives and locked art without reading session logs."""
import argparse
import hashlib
import json
import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ART = "98a9db8a6b1a65116b1abfa2ee136118d914626c165ab1f055fe8377ab716c82"
NOTICES = {
    "Shenshen-ASSET_LICENSE.md": "99ed5e78df03f72a73e3d9d7ab3e0a8e6cf6a68d1c9494fdb8634cd2eaafcbc2",
    "Shenshen-LEGAL_NOTICE.md": "320507980fe6ae4e7b6c557e4ea963468a48a870d07905f08efa68702a5c4eb5",
    "YunYueSama-ASSET_LICENSE.md": "6ec5e61796b95f10eec94d46ec48c287a708fabdd494241f0d1d6cc64864625c",
    "YunYueSama-LICENSE.txt": "a8191ae2c7517f8cb2326d37cd62f84cfd9c2e18cefe113077897c642dc7912b",
}
CHECKS = {
    "home path": rb"(?:/(?:Users|home)/[\w.-]+|[A-Za-z]:[\\/]Users[\\/][\w.-]+)",
    "email": rb"[A-Za-z0-9_.+%-]{1,64}@[A-Za-z0-9.-]+\.[A-Za-z]{2,}",
    "credential": rb"(?:gh[pousr]_[A-Za-z0-9_]{24,}|github_pat_[A-Za-z0-9_]{30,}|sk-(?:proj-)?[A-Za-z0-9_-]{20,}|AKIA[A-Z0-9]{16}|-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----|[?&]sig=[%A-Za-z0-9/+]{15,})",
    "assigned secret": rb"""(?i)(?:password|api[_-]?key|secret|access[_-]?token)\s*[:=]\s*["'][a-z0-9+/=_-]{12,}["']""",
    "session record": rb'(?m)^\s*\{[^\n]{0,160}"type"\s*:\s*"session_meta"\s*,\s*"payload"\s*:\s*\{' ,
}
COMPILED = {k: re.compile(v) for k,v in CHECKS.items()}

def require(condition, message):
    if not condition:
        raise SystemExit(message)

def audit(name, data):
    path = Path(name)
    require(not path.is_absolute() and ".." not in path.parts and
            all(p != ".DS_Store" and p != "__MACOSX" and not p.startswith("._") for p in path.parts)
            and path.suffix not in (".jsonl", ".log"), f"Unexpected file: {name}")
    for check, pattern in COMPILED.items():
        require(not pattern.search(data), f"{check} in {name}")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dist", type=Path, default=ROOT/"dist")
    dist = parser.parse_args().dist
    source = 0
    for p in ROOT.rglob("*"):
        parts=p.relative_to(ROOT).parts
        if any(k in {".git","build","dist","__pycache__","node_modules"} for k in parts) or not p.is_file():
            continue
        audit(str(p.relative_to(ROOT)),p.read_bytes())
        source += 1
    for name, digest in NOTICES.items():
        require(hashlib.sha256((ROOT/"THIRD_PARTY_NOTICES"/name).read_bytes()).hexdigest()==digest, name)
    native = (ROOT/"codex-pet/spritesheet.webp").read_bytes()
    require(hashlib.sha256(native).hexdigest()==ART, "Native art differs from accepted version")
    meta = json.loads((ROOT/"codex-pet/pet.json").read_bytes())
    require(meta["id"]=="shenshen-rice" and meta["spriteVersionNumber"]==2, "Invalid pet identity")
    for report in ("validation","quality"):
        qa = json.loads((ROOT/"checks"/(report+".json")).read_bytes())
        require(qa["ok"] and qa["errors"]==qa["warnings"]==[] and qa["sha256"]==ART, report)
    for product in ("codex-pet","macos-app"):
        path = dist / f"shenshen-rice-{product}-v1.6.zip"
        with zipfile.ZipFile(path) as z:
            require(z.testzip() is None, "Bad ZIP CRC")
            require(len(z.namelist())==len(set(z.namelist())), "Duplicate ZIP member")
            for name in z.namelist():
                audit(name,z.read(name))
            for name in ["LICENSE","ASSET_LICENSE.md", *["THIRD_PARTY_NOTICES/"+n for n in NOTICES]]:
                require(z.read(name)==(ROOT/name).read_bytes(), f"Notice mismatch: {name}")
            if product=="codex-pet":
                require(z.read("shenshen-rice/spritesheet.webp")==native, "Packed native art differs")
                require(z.read("shenshen-rice/pet.json")==(ROOT/"codex-pet/pet.json").read_bytes(), "Packed manifest differs")
            else:
                require(z.getinfo("深深.app/Contents/MacOS/Shenshen").external_attr>>16 & 0o111,"Missing executable bit")
                require(z.read("深深.app/Contents/Resources/companion.html")==(ROOT/"web-preview/index.html").read_bytes(),"Web and app pages differ")
        print(hashlib.sha256(path.read_bytes()).hexdigest(),path.name)
    print(f"PASS: {source} source files, two archives, four unchanged notices, zero scan matches")

if __name__ == "__main__":
    main()
