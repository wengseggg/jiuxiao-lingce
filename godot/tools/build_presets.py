#!/usr/bin/env python3
"""Rebuild 10 legal single-faction presets from the exported card data.

Rule:
  hero signature cards + one chosen non-neutral faction + neutral cards
The chosen faction may differ from the hero's faction.
"""
from __future__ import annotations

import json
import shutil
from pathlib import Path

DATA = Path(__file__).resolve().parents[1] / "data"
FACTIONS = ["玄门", "四海", "山精", "九幽", "雷部"]
CODES = {"玄门": "MEN", "四海": "HAI", "山精": "FOREST", "九幽": "GHOST", "雷部": "THUNDER"}
NAMES = {
    ("qinglan", "玄门"): ("观星玄门", "控制 · 资源"),
    ("qinglan", "四海"): ("观星潮汐", "中速 · 龙潮"),
    ("qinglan", "山精"): ("观星山林", "铺场 · 山精"),
    ("qinglan", "九幽"): ("观星黄泉", "资源 · 冥府"),
    ("qinglan", "雷部"): ("观星雷罚", "反击 · 连锁"),
    ("chixiao", "玄门"): ("龙渊玄门", "术法 · 龙渊"),
    ("chixiao", "四海"): ("龙渊四海", "龙兽 · 铺场"),
    ("chixiao", "山精"): ("龙渊山林", "中速 · 山精"),
    ("chixiao", "九幽"): ("龙渊黄泉", "中速 · 冥府"),
    ("chixiao", "雷部"): ("龙渊雷部", "反击 · 雷部"),
}


def main() -> None:
    cards = {c["id"]: c for c in json.loads((DATA / "cards.json").read_text(encoding="utf-8"))}
    heroes = json.loads((DATA / "heroes.json").read_text(encoding="utf-8"))

    def max_copies(card: dict, hero_id: str) -> int:
        if card.get("maxCopies", 0):
            return card["maxCopies"]
        return 1 if card.get("signatureOwner") == hero_id else 2

    def legal(card: dict, hero_id: str, faction: str) -> bool:
        if not card or card.get("token"):
            return False
        owner = card.get("signatureOwner") or ""
        if owner and owner != hero_id:
            return False
        if owner == hero_id:
            return True
        return card.get("faction") == "中立" or card.get("faction") == faction

    presets = []
    for hero in heroes:
        hid = hero["id"]
        for faction in FACTIONS:
            signature = [
                c for c in cards.values()
                if c.get("signatureOwner") == hid and not c.get("extra") and not c.get("token")
            ]
            deck = [c["id"] for c in signature]
            pool = [
                c for c in cards.values()
                if legal(c, hid, faction) and not c.get("extra") and c["id"] not in deck
            ]
            pool.sort(key=lambda c: (c["cost"], 0 if c["type"] == "monster" else 1, c["name"]))
            index = 0
            while len(deck) < 30 and pool:
                card = pool[index % len(pool)]
                if deck.count(card["id"]) < max_copies(card, hid):
                    deck.append(card["id"])
                index += 1
                if index > len(pool) * 10:
                    break
            extra = []
            for card in cards.values():
                if not card.get("extra") or card.get("token"):
                    continue
                if not legal(card, hid, faction):
                    continue
                if card.get("signatureOwner") == hid or card.get("faction") in ("中立", faction):
                    extra.append(card["id"])
            extra = sorted(set(extra), key=lambda cid: (cards[cid]["cost"], cards[cid]["name"]))[:10]
            name, role = NAMES[(hid, faction)]
            presets.append({
                "code": f"JX-{hid[0].upper()}-{CODES[faction]}",
                "hero": hid,
                "faction": faction,
                "name": name,
                "role": role,
                "difficulty": 3,
                "tagline": f"{faction}单门派 · 本命牌 + 中立牌",
                "deck": deck,
                "extra": extra,
                "sideboard": [],
            })
            assert len(deck) == 30

    # Manual designer deck overrides live in data/decks/*.json.
    manual_dir = DATA / "decks"
    if manual_dir.exists():
        by_code = {p["code"]: i for i, p in enumerate(presets)}
        for deck_file in sorted(manual_dir.glob("*.json")):
            deck = json.loads(deck_file.read_text(encoding="utf-8"))
            if deck["code"] in by_code:
                presets[by_code[deck["code"]]] = deck
            else:
                presets.append(deck)

    target = DATA / "presets.json"
    if target.exists():
        shutil.copy2(target, DATA / "legacy_presets.json")
    target.write_text(json.dumps(presets, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"wrote {len(presets)} legal presets")


if __name__ == "__main__":
    main()
