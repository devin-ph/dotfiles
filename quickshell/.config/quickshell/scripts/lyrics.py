#!/usr/bin/python3
"""Lyrics for the media sheet (Lyrics.qml), from LRCLIB (https://lrclib.net).

    lyrics.py --title T --artist A [--album B] [--duration SECONDS] [--loose]

Prints one JSON object on stdout:

    {"kind": "synced", "lines": [{"t": 12.3, "text": "..."}, ...]}   timed lines; a break
                                                                      (intro, long pause) has text ""
    {"kind": "plain", "lines": [{"text": "..."}, ...]}               no timestamps
    {"kind": "instrumental"}  /  {"kind": "none"}
    {"kind": "error"}                                                offline or the server failed

Only the track's title, artist, album and length leave the machine. Answers are cached in
$XDG_CACHE_HOME/quickshell/lyrics, so a track is asked once, "none" included; an error (offline,
a server failure) is not kept. --loose is for browser players, whose titles
carry video tags ("(Official MV)"): the title is cleaned and searched, and a result counts only
when its length is within two seconds of the track's, so a wrong song's words never show.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import sys
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request

API = "https://lrclib.net/api"
AGENT = "quickshell-lyrics/1.0"
TOLERANCE = 2.0
BREAK = 5.0
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "quickshell" / "lyrics"
VIDEO_TAGS = re.compile(r"official|video|audio|lyrics?|\bm/?v\b|visuali[sz]er|\bhd\b|\b4k\b|color coded|karaoke|vietsub|engsub", re.I)
STAMP = re.compile(r"\[(\d{1,3}):(\d{1,2}(?:[.:]\d{1,3})?)\]")


def fold(text):
    """Lower case without accents (Sơn Tùng → son tung), for comparing names."""
    text = unicodedata.normalize("NFKD", str(text or "").replace("đ", "d").replace("Đ", "D"))
    return re.sub(r"[^a-z0-9]+", " ", "".join(c for c in text if not unicodedata.combining(c)).lower()).strip()


def clean_title(title):
    """A browser tab's title without its video tags: "(Official MV)", "| OFFICIAL MUSIC VIDEO"."""
    title = re.sub(r"[\(\[【][^\)\]】]*[\)\]】]", lambda m: "" if VIDEO_TAGS.search(m.group(0)) else m.group(0), title)
    parts = re.split(r"\s[|｜]\s", title)
    title = " ".join(part for part in parts if len(parts) == 1 or not VIDEO_TAGS.search(part))
    return re.sub(r"\s+", " ", title).strip(" -–—")


def clean_artist(artist):
    return re.sub(r"\s*-\s*Topic$|VEVO$|\s+Official$", "", str(artist or ""), flags=re.I).strip()


def request(path, params):
    url = API + path + "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={"User-Agent": AGENT})
    try:
        with urllib.request.urlopen(req, timeout=10) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return None
        raise


def parse_synced(text):
    offset = 0.0
    timed = []
    for raw in text.splitlines():
        tag = re.match(r"\[offset:\s*([+-]?\d+)\]", raw.strip(), re.I)
        if tag:
            offset = int(tag.group(1)) / 1000
            continue
        stamps = STAMP.findall(raw)
        if not stamps:
            continue
        words = STAMP.sub("", raw).strip()
        for minutes, seconds in stamps:
            timed.append((int(minutes) * 60 + float(seconds.replace(":", ".")) - offset, words))
    timed.sort(key=lambda line: line[0])
    lines = []
    # An empty line stays only as a break before a long pause; an intro gets one too.
    if timed and timed[0][0] >= BREAK:
        lines.append({"t": 0.0, "text": ""})
    for i, (t, words) in enumerate(timed):
        following = timed[i + 1][0] if i + 1 < len(timed) else None
        if words:
            lines.append({"t": round(max(0.0, t), 2), "text": words})
        elif following is not None and following - t >= BREAK and lines and lines[-1]["text"]:
            lines.append({"t": round(max(0.0, t), 2), "text": ""})
    return lines


def answer(record):
    if not record:
        return {"kind": "none"}
    if record.get("instrumental"):
        return {"kind": "instrumental"}
    if record.get("syncedLyrics"):
        lines = parse_synced(record["syncedLyrics"])
        if any(line["text"] for line in lines):
            return {"kind": "synced", "lines": lines}
    if record.get("plainLyrics"):
        return {"kind": "plain", "lines": [{"text": line.strip()} for line in record["plainLyrics"].splitlines()]}
    return {"kind": "none"}


def best(results, duration, artist):
    """The closest search result: its length within tolerance, synced lyrics first."""
    fits = [r for r in results or [] if duration and abs(float(r.get("duration") or 0) - duration) <= TOLERANCE]
    if artist:
        named = [r for r in fits if fold(artist) in fold(r.get("artistName")) or fold(r.get("artistName")) in fold(artist)]
        fits = named or fits
    fits.sort(key=lambda r: (not r.get("syncedLyrics"), r.get("instrumental", False), abs(float(r.get("duration") or 0) - duration)))
    return fits[0] if fits else None


def look_up(title, artist, album, duration, loose):
    if loose:
        title, artist = clean_title(title), clean_artist(artist)
        if not title or not duration:
            return {"kind": "none"}
        query = title if fold(artist) in fold(title) else (title + " " + artist).strip()
        return answer(best(request("/search", {"q": query}), duration, None))
    if duration:
        params = {"track_name": title, "artist_name": artist, "duration": round(duration)}
        if album:
            params["album_name"] = album
        found = request("/get", params)
        if found:
            return answer(found)
    if not duration:
        return {"kind": "none"}
    return answer(best(request("/search", {"track_name": title, "artist_name": artist}), duration, artist))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--title", required=True)
    parser.add_argument("--artist", default="")
    parser.add_argument("--album", default="")
    parser.add_argument("--duration", type=float, default=0.0)
    parser.add_argument("--loose", action="store_true")
    args = parser.parse_args()
    duration = args.duration if args.duration > 0 else 0.0
    key = "\n".join([fold(args.title), fold(args.artist), fold(args.album), str(round(duration)), "loose" if args.loose else "exact"])
    path = CACHE / (hashlib.sha1(key.encode()).hexdigest() + ".json")
    try:
        print(json.dumps(json.loads(path.read_text()), ensure_ascii=False))
        return
    except (OSError, ValueError):
        pass
    try:
        result = look_up(args.title, args.artist, args.album, duration, args.loose)
    except (OSError, ValueError, urllib.error.URLError):
        print(json.dumps({"kind": "error"}))
        return
    result["at"] = int(time.time())
    try:
        CACHE.mkdir(parents=True, exist_ok=True)
        temporary = path.with_suffix(".tmp")
        temporary.write_text(json.dumps(result, ensure_ascii=False))
        temporary.replace(path)
    except OSError:
        pass
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    sys.exit(main())
