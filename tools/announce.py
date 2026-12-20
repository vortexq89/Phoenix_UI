#!/usr/bin/env python3
"""Post a Phoenix UI release note to the vq8s.com Discord changelog channel.

One message per user-visible release, always in the same shape: an embed in Phoenix's colour (#FF7D0A) whose title
is "Phoenix UI <version> · <date>", linking to the project page, with a few short lines written for players.

    python3 tools/announce.py notes.txt              # post (notes: one line per change, "- " optional)
    python3 tools/announce.py notes.txt --dry-run    # print the message, send nothing
    python3 tools/announce.py notes.txt --version 2.0.0-beta2 --date "20 Dec 2026"

The webhook comes from DISCORD_WEBHOOK_VQ8S, read from the environment or the git-ignored .env at the repository
root. It is never printed. A failed post prints "ANNOUNCE FAILED" with the reason and exits 0: it never stops a
release. A message already sent (same title and lines) is not sent twice unless --force is given; the record is
kept in .release/announced.log (git-ignored).
"""
import argparse
import datetime
import hashlib
import json
import os
import re
import sys
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAME = "Phoenix UI"
COLOUR = 0xFF7D0A  # Core/Theme.lua, the "phoenix" preset's primary colour
PAGE = "https://vq8s.com/phoenix-ui"
FOOTER = "Retail and WoW Forever · vq8s.com/phoenix-ui"
MAX_LINES = 8
LOG = os.path.join(ROOT, ".release", "announced.log")


def webhook():
    url = os.environ.get("DISCORD_WEBHOOK_VQ8S")
    if url:
        return url.strip()
    path = os.path.join(ROOT, ".env")
    if os.path.exists(path):
        for line in open(path, encoding="utf-8"):
            m = re.match(r"\s*DISCORD_WEBHOOK_VQ8S\s*=\s*(\S+)", line)
            if m:
                return m.group(1).strip().strip('"').strip("'")
    return None


def toc_version():
    for line in open(os.path.join(ROOT, "Phoenix_UI.toc"), encoding="utf-8"):
        m = re.match(r"## Version:\s*(\S+)", line)
        if m and "@" not in m.group(1):
            return m.group(1)
    return None


def read_lines(path):
    out = []
    for line in open(path, encoding="utf-8"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        out.append(re.sub(r"^[-*•]\s*", "", line))
    return out


def build(version, date, lines):
    title = " · ".join(p for p in (NAME, version, date) if p)
    body = "\n".join("• " + l for l in lines[:MAX_LINES])
    body += "\n\n[Phoenix UI on vq8s.com](" + PAGE + ")"
    return {
        "username": NAME,
        "allowed_mentions": {"parse": []},
        "embeds": [{
            "title": title,
            "url": PAGE,
            "color": COLOUR,
            "description": body,
            "footer": {"text": FOOTER},
        }],
    }


def sent_before(key):
    return os.path.exists(LOG) and key in open(LOG, encoding="utf-8").read().split()


def remember(key):
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(key + "\n")


def post(url, payload):
    req = urllib.request.Request(url + ("&" if "?" in url else "?") + "wait=true",
                                 data=json.dumps(payload).encode("utf-8"),
                                 headers={"Content-Type": "application/json", "User-Agent": "PhoenixUI-announce"},
                                 method="POST")
    with urllib.request.urlopen(req, timeout=20) as r:
        return r.status


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("notes", help="file with one short, player-facing line per change")
    ap.add_argument("--version", help="defaults to the ## Version of Phoenix_UI.toc")
    ap.add_argument("--date", help='defaults to today, e.g. "20 Dec 2026"')
    ap.add_argument("--dry-run", action="store_true", help="print the message and send nothing")
    ap.add_argument("--force", action="store_true", help="send even if this exact message was sent before")
    a = ap.parse_args()

    lines = read_lines(a.notes)
    if not lines:
        print("announce: no lines in", a.notes, "- nothing to post")
        return 0
    if len(lines) > MAX_LINES:
        print("announce: %d lines given, only the first %d are posted" % (len(lines), MAX_LINES))
    version = a.version or toc_version()
    date = a.date or datetime.date.today().strftime("%-d %b %Y")
    payload = build(version, date, lines)
    key = hashlib.sha1(json.dumps(payload["embeds"][0], sort_keys=True).encode("utf-8")).hexdigest()[:16]

    if a.dry_run:
        print(json.dumps(payload, indent=2, ensure_ascii=False))
        return 0
    if sent_before(key) and not a.force:
        print("announce: this message was already sent (%s); use --force to send it again" % key)
        return 0
    url = webhook()
    if not url:
        print("ANNOUNCE FAILED: DISCORD_WEBHOOK_VQ8S is not set (environment or .env)")
        return 0
    try:
        status = post(url, payload)
    except urllib.error.HTTPError as e:
        print("ANNOUNCE FAILED: Discord answered HTTP %d" % e.code)
        return 0
    except Exception as e:  # network down, proxy refusal, timeout: report, never stop the release
        print("ANNOUNCE FAILED: %s" % type(e).__name__)
        return 0
    if 200 <= status < 300:
        remember(key)
        print("announce: posted to the changelog channel (HTTP %d)" % status)
    else:
        print("ANNOUNCE FAILED: Discord answered HTTP %d" % status)
    return 0


if __name__ == "__main__":
    sys.exit(main())
