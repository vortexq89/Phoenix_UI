#!/usr/bin/env python3
"""Packs what players download, one zip for each game, from the last commit (never from the working folder):

  python3 tools/package.py --out DIR

What stays out and which folder stands next to Vortex_UI is read from .pkgmeta, as CurseForge's packager does. A folder without a
<name>_Forever.toc is not for WoW Forever and is left out of its zip. The same commit always gives the same zip.
"""
import argparse
import hashlib
import io
import pathlib
import re
import subprocess
import sys
import tarfile
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
MAIN = "Vortex_UI"


def rules():
    text = (ROOT / ".pkgmeta").read_text(encoding="utf-8")
    moved = re.findall(r"^  %s/(\S+): (\S+)$" % MAIN, text, re.M)
    ignored = re.findall(r"^  - (\S+)$", text.split("\nignore:\n")[1], re.M)
    return dict(moved), set(ignored) | {".pkgmeta"}


def committed():
    data = subprocess.run(["git", "archive", "--format=tar", "HEAD"], cwd=ROOT, check=True, capture_output=True).stdout
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:
        return {m.name: tar.extractfile(m).read() for m in tar if m.isfile()}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--out", required=True, type=pathlib.Path)
    out = ap.parse_args().out
    out.mkdir(parents=True, exist_ok=True)
    moved, ignored = rules()
    files = {name: data for name, data in committed().items() if name.split("/")[0] not in ignored}
    versions = {re.search(rb"^## Version: (\S+)", data, re.M).group(1).decode() for name, data in files.items() if name.endswith(".toc")}
    if len(versions) != 1:
        sys.exit("package: the TOC files name more than one version: " + ", ".join(sorted(versions)))
    beside = {name.split("/")[0] for name in files if re.match(r"(Vortex_UI_\w+|Phoenix_UI)/", name)}
    if beside != set(moved):
        sys.exit("package: .pkgmeta does not name the same folders as the repository: " + ", ".join(sorted(beside ^ set(moved))))
    for game in ("Retail", "Forever"):
        path = out / f"{MAIN}-{versions.copy().pop()}-{game}.zip"
        count = 0
        with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
            for name in sorted(files):
                top = name.split("/")[0]
                if game == "Forever" and top in moved and f"{top}/{top}_Forever.toc" not in files:
                    continue
                info = zipfile.ZipInfo(name if top in moved else f"{MAIN}/{name}", (2026, 1, 1, 0, 0, 0))
                info.compress_type, info.external_attr = zipfile.ZIP_DEFLATED, 0o644 << 16
                z.writestr(info, files[name])
                count += 1
        print(f"{path.name}  {count} files  {path.stat().st_size / 1e6:.1f} MB  sha256 {hashlib.sha256(path.read_bytes()).hexdigest()}")


if __name__ == "__main__":
    main()
