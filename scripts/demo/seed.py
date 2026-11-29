#!/usr/bin/env python3
"""Writes non-personal sample history for screenshots and the demo video.

Usage: seed.py <path/to/history.json>
"""
import json
import sys
import time
import uuid

# Apple's reference date (2001-01-01) — the app's JSONEncoder stores Dates as seconds since it.
REFERENCE = 978307200
now = time.time() - REFERENCE

# (text, minutes ago, favorite)
ITEMS = [
    ("https://developer.apple.com/documentation/swiftui", 2, False),
    ("func greet(_ name: String) -> String {\n    \"Hello, \\(name)!\"\n}", 6, True),
    ("Meeting notes — Design sync\n• Ship the glass toolbar\n• Review empty states\n• Next sync: Thursday 10:00", 18, False),
    ("git switch -c feature/liquid-glass && git push -u origin HEAD", 42, False),
    ("{ \"name\": \"Clipboard Tool\", \"platform\": \"macOS\", \"version\": \"1.0\" }", 95, False),
    ("[Full name]\n[Street address]\n[City], [State] [ZIP]\n[Country]", 180, True),
    ("Thanks for the update! I'll review it this afternoon and get back to you.", 320, False),
    ("SELECT title, created_at FROM notes ORDER BY created_at DESC LIMIT 20;", 60 * 26, True),
    ("brew install --cask visual-studio-code", 60 * 50, False),
    ("Lorem ipsum dolor sit amet, consectetur adipiscing elit.", 60 * 24 * 6, False),
]

items = []
for text, minutes, favorite in ITEMS:
    t = now - minutes * 60
    items.append({
        "id": str(uuid.uuid4()).upper(),
        "text": text,
        "createdAt": t,
        "lastCopiedAt": t,
        "isFavorite": favorite,
        "characterCount": len(text),
    })

with open(sys.argv[1], "w", encoding="utf-8") as f:
    json.dump(items, f, ensure_ascii=False)
print(f"seeded {len(items)} items")
