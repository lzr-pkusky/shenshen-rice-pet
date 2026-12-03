"""Package the two tested products with their distinct usage notes and notices."""
import os
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT / "dist"

def package(name, files):
    DIST.mkdir(exist_ok=True)
    target = DIST / f"shenshen-rice-{name}-v1.6.zip"
    with tempfile.NamedTemporaryFile(dir=DIST, suffix=".zip", delete=False) as tmp:
        temporary = Path(tmp.name)
    try:
        with zipfile.ZipFile(temporary, "w", zipfile.ZIP_DEFLATED) as archive:
            for source, dest in files:
                archive.write(source, dest)
            for notice in [ROOT / "LICENSE", ROOT / "ASSET_LICENSE.md", *sorted((ROOT / "THIRD_PARTY_NOTICES").iterdir())]:
                archive.write(notice, notice.relative_to(ROOT))
        with zipfile.ZipFile(temporary) as archive:
            if archive.testzip() is not None:
                raise ValueError("ZIP integrity check failed")
        temporary.chmod(0o644)
        os.replace(temporary, target)
        print(target.name)
    finally:
        temporary.unlink(missing_ok=True)

if __name__ == "__main__":
    app = ROOT / "build/深深.app"
    if not (app / "Contents/MacOS/Shenshen").is_file():
        raise SystemExit("Build macos-app/build_app.sh first")
    package("codex-pet", [(ROOT / "codex-pet" / f, "shenshen-rice/" + f) for f in ("pet.json", "spritesheet.webp")] +
            [(ROOT / "codex-pet/README.md", "README.md")])
    members = [(p, p.relative_to(app.parent)) for p in sorted(app.rglob("*"))
               if p.is_file() and not any(part.startswith(".") for part in p.relative_to(app).parts)]
    package("macos-app", [*members, (ROOT / "macos-app/README.md", "README.md")])
