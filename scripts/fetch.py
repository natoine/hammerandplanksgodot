#!/usr/bin/env python3
"""Télécharge les outils, bibliothèques et modèles listés dans dependencies.json, avec vérification SHA-256.

    python3 scripts/fetch.py                 # développement sous Linux : groupes dev et models
    python3 scripts/fetch.py windows         # de quoi compiler et exporter pour Windows
    python3 scripts/fetch.py compare         # ancien modèle, pour la comparaison

Un fichier dont l'empreinte diffère est supprimé et n'est jamais extrait.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
import sys
import tarfile
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MANIFEST = Path(__file__).resolve().parent / "dependencies.json"
DEFAULT_GROUPS = ["dev", "models"]
MARKER = ".fetched-sha256"


class ChecksumError(RuntimeError):
    pass


def sha256(path: Path) -> str:
    with open(path, "rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def download(url: str, target: Path, expected: str) -> None:
    """Télécharge vers un fichier temporaire ; `target` n'existe que si l'empreinte est bonne."""
    target.parent.mkdir(parents=True, exist_ok=True)
    partial = target.with_name(target.name + ".part")
    try:
        request = urllib.request.Request(url, headers={"User-Agent": "fetch-script"})
        with urllib.request.urlopen(request, timeout=60) as response, open(partial, "wb") as out:
            shutil.copyfileobj(response, out, 1 << 20)
        actual = sha256(partial)
        if actual != expected:
            raise ChecksumError(f"empreinte inattendue pour {url}\n  attendue : {expected}\n  reçue    : {actual}")
        partial.replace(target)
    finally:
        partial.unlink(missing_ok=True)


def extract(archive: Path, dest: Path, only: list[str] | None = None) -> None:
    if zipfile.is_zipfile(archive):
        with zipfile.ZipFile(archive) as z:
            for info in z.infolist():
                if only is not None and info.filename not in only:
                    continue
                out = Path(z.extract(info, dest))
                if (info.external_attr >> 16) & 0o111 and out.is_file():
                    out.chmod(0o755)
    else:
        with tarfile.open(archive) as t:
            members = [m for m in t.getmembers() if only is None or m.name in only]
            t.extractall(dest, members=members, filter="data")


def fetch_file(entry: dict, root: Path) -> str:
    dest = root / entry["dest"]
    expected = entry["sha256"]
    if not entry.get("extract"):
        if dest.is_file() and sha256(dest) == expected:
            return "déjà présent"
        download(entry["url"], dest, expected)
        return "téléchargé"
    marker = dest / MARKER
    if marker.is_file() and marker.read_text().strip() == expected:
        return "déjà présent"
    archive = dest.with_name(dest.name + ".archive")
    download(entry["url"], archive, expected)
    try:
        if dest.exists():
            shutil.rmtree(dest)
        dest.mkdir(parents=True)
        extract(archive, dest, entry.get("only"))
        marker.write_text(expected + "\n")
    finally:
        archive.unlink(missing_ok=True)
    return "téléchargé"


def fetch_git(entry: dict, root: Path) -> str:
    """Clone au commit exact : l'identifiant du commit garantit le contenu."""
    dest = root / entry["dest"]

    def git(*args: str) -> str:
        return subprocess.run(["git", "-C", str(dest), *args], check=True, capture_output=True, text=True).stdout.strip()

    copy = entry.get("copy")
    if (dest / ".git").exists() and git("rev-parse", "HEAD") == entry["commit"]:
        if copy and not (root / copy["to"]).exists():
            shutil.copytree(dest / copy["from"], root / copy["to"])
        return "déjà présent"
    dest.mkdir(parents=True, exist_ok=True)
    if not (dest / ".git").exists():
        git("init", "-q")
    git("fetch", "-q", "--depth", "1", entry["url"], entry["commit"])
    git("checkout", "-q", "--detach", entry["commit"])
    if copy:
        shutil.rmtree(root / copy["to"], ignore_errors=True)
        shutil.copytree(dest / copy["from"], root / copy["to"])
    return "téléchargé"


def main(argv: list[str] | None = None) -> int:
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    groups = sorted({e["group"] for e in manifest["files"] + manifest["git"]})
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("groups", nargs="*", help=f"groupes : {', '.join(groups)} (défaut : dev models)")
    args = parser.parse_args(argv)
    wanted = args.groups or DEFAULT_GROUPS
    if unknown := set(wanted) - set(groups):
        parser.error(f"groupe inconnu : {', '.join(sorted(unknown))}")
    for kind, fetch in (("files", fetch_file), ("git", fetch_git)):
        for entry in manifest[kind]:
            if entry["group"] in wanted:
                print(f"{entry['name']}... ", end="", flush=True)
                try:
                    print(fetch(entry, ROOT))
                except (OSError, ChecksumError, subprocess.CalledProcessError) as e:
                    print(f"ÉCHEC\n{e}", file=sys.stderr)
                    return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
