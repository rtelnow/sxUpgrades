#!/usr/bin/env python3
"""Generate the normalized Sx Upgrades TBC source pack from AtlasLootClassic.

The generator reads AtlasLoot's TBC source index, dungeon/raid tables, vendor
collections, faction rewards, and explicitly named quest groups. It does not
copy AtlasLoot UI code and never guesses an item source: unresolved records
remain absent from the generated pack and are represented as unknown by the
runtime index.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Dict, Iterable, List, Optional, Tuple


PACK_VERSION = 20260718
EXPECTED_LICENSE = "GPL v2"

INSTANCE_NAMES = {
    "HellfireRamparts": ("Hellfire Ramparts", "Бастионы Адского Пламени"),
    "TheBloodFurnace": ("The Blood Furnace", "Кузня Крови"),
    "TheShatteredHalls": ("The Shattered Halls", "Разрушенные залы"),
    "Mana-Tombs": ("Mana-Tombs", "Гробницы Маны"),
    "AuchenaiCrypts": ("Auchenai Crypts", "Аукенайские гробницы"),
    "SethekkHalls": ("Sethekk Halls", "Сетеккские залы"),
    "ShadowLabyrinth": ("Shadow Labyrinth", "Темный лабиринт"),
    "TheSlavePens": ("The Slave Pens", "Узилище"),
    "TheUnderbog": ("The Underbog", "Нижетопь"),
    "TheSteamvault": ("The Steamvault", "Паровое подземелье"),
    "OldHillsbradFoothills": ("Old Hillsbrad Foothills", "Старые предгорья Хилсбрада"),
    "TheBlackMorass": ("The Black Morass", "Черные топи"),
    "TheArcatraz": ("The Arcatraz", "Аркатрац"),
    "TheBotanica": ("The Botanica", "Ботаника"),
    "TheMechanar": ("The Mechanar", "Механар"),
    "MagistersTerrace": ("Magisters' Terrace", "Терраса Магистров"),
    "Karazhan": ("Karazhan", "Каражан"),
    "ZulAman": ("Zul'Aman", "Зул'Аман"),
    "WorldBossesBC": ("World Bosses", "Мировые боссы"),
    "MagtheridonsLair": ("Magtheridon's Lair", "Логово Магтеридона"),
    "GruulsLair": ("Gruul's Lair", "Логово Груула"),
    "SerpentshrineCavern": ("Serpentshrine Cavern", "Змеиное святилище"),
    "TempestKeep": ("Tempest Keep", "Крепость Бурь"),
    "HyjalSummit": ("Hyjal Summit", "Вершина Хиджала"),
    "BlackTemple": ("Black Temple", "Черный храм"),
    "SunwellPlateau": ("Sunwell Plateau", "Плато Солнечного Колодца"),
}

SOURCE_TYPE_NAMES = {
    4: "First Aid",
    5: "Blacksmithing",
    6: "Leatherworking",
    7: "Alchemy",
    8: "Herbalism",
    9: "Cooking",
    10: "Mining",
    11: "Tailoring",
    12: "Engineering",
    13: "Enchanting",
    14: "Fishing",
    15: "Skinning",
    16: "Rogue: Poisons",
    17: "Jewelcrafting",
    18: "Inscription",
}


class SourceGenerationError(RuntimeError):
    pass


class LuaTableParser:
    """Small parser for the literal-only SOURCE_DATA table used by AtlasLoot."""

    TOKEN = re.compile(
        r"\s+|--\[\[.*?\]\]|--[^\n]*|"
        r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|'
        r"-?\d+|[A-Za-z_][A-Za-z0-9_]*|[{}\[\]=,;]",
        re.DOTALL,
    )

    def __init__(self, text: str) -> None:
        self.tokens: List[str] = []
        position = 0
        for match in self.TOKEN.finditer(text):
            skipped = text[position : match.start()]
            if skipped.strip():
                raise SourceGenerationError(f"Unsupported Lua near: {skipped[:40]!r}")
            token = match.group(0)
            position = match.end()
            if token.isspace() or token.startswith("--"):
                continue
            self.tokens.append(token)
        if text[position:].strip():
            raise SourceGenerationError(f"Unsupported Lua tail: {text[position:position + 40]!r}")
        self.position = 0

    def peek(self, offset: int = 0) -> Optional[str]:
        index = self.position + offset
        return self.tokens[index] if index < len(self.tokens) else None

    def take(self, expected: Optional[str] = None) -> str:
        token = self.peek()
        if token is None:
            raise SourceGenerationError("Unexpected end of Lua table")
        if expected is not None and token != expected:
            raise SourceGenerationError(f"Expected {expected!r}, got {token!r}")
        self.position += 1
        return token

    def parse(self) -> Any:
        value = self.parse_value()
        if self.peek() is not None:
            raise SourceGenerationError(f"Unexpected token after Lua table: {self.peek()!r}")
        return value

    def parse_value(self) -> Any:
        token = self.peek()
        if token == "{":
            return self.parse_table()
        if token and token[0] in ('"', "'"):
            self.take()
            if token[0] == '"':
                return json.loads(token)
            body = token[1:-1].replace('\\\'', "'").replace('\\\\', '\\')
            return body
        if token and re.fullmatch(r"-?\d+", token):
            self.take()
            return int(token)
        if token == "true":
            self.take()
            return True
        if token == "false":
            self.take()
            return False
        if token == "nil":
            self.take()
            return None
        raise SourceGenerationError(f"Unsupported Lua value: {token!r}")

    def parse_table(self) -> Dict[Any, Any]:
        self.take("{")
        result: Dict[Any, Any] = {}
        next_index = 1

        while self.peek() != "}":
            if self.peek() == "[":
                self.take("[")
                key = self.parse_value()
                self.take("]")
                self.take("=")
                value = self.parse_value()
            elif (
                self.peek()
                and re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", self.peek() or "")
                and self.peek(1) == "="
            ):
                key = self.take()
                self.take("=")
                value = self.parse_value()
            else:
                key = next_index
                value = self.parse_value()
                next_index += 1

            result[key] = value
            if isinstance(key, int) and key >= next_index:
                next_index = key + 1

            if self.peek() in (",", ";"):
                self.take()
            elif self.peek() != "}":
                raise SourceGenerationError(f"Expected a Lua table separator, got {self.peek()!r}")

        self.take("}")
        return result


@dataclass
class SourceEntry:
    source_index: int
    name_en: Optional[str]
    name_ru: Optional[str]
    npc_id: Optional[int]
    atlas_map_boss_id: Optional[int]
    extra_list: bool
    ignore_as_source: bool
    special_type: Optional[str]
    boss_key: Optional[str] = None

    @property
    def is_boss(self) -> bool:
        if self.extra_list or self.ignore_as_source or self.special_type == "vendor":
            return False
        return self.name_en is not None and (
            self.npc_id is not None or self.atlas_map_boss_id is not None
        )


@dataclass
class InstanceData:
    key: str
    order: int
    kind: str
    name_en: str
    name_ru: str
    entries: Dict[int, SourceEntry]

    @property
    def bosses(self) -> List[SourceEntry]:
        return [entry for _, entry in sorted(self.entries.items()) if entry.is_boss]


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest().upper()


def lua_string(value: str) -> str:
    escaped = value.replace("\\", "\\\\").replace('"', '\\"')
    escaped = escaped.replace("\r", "\\r").replace("\n", "\\n")
    return f'"{escaped}"'


def extract_balanced(text: str, start: int, opener: str = "{", closer: str = "}") -> Tuple[str, int]:
    if start >= len(text) or text[start] != opener:
        raise SourceGenerationError(f"Expected {opener!r} at offset {start}")

    depth = 0
    index = start
    quote: Optional[str] = None
    line_comment = False
    block_comment = False

    while index < len(text):
        char = text[index]
        next_char = text[index + 1] if index + 1 < len(text) else ""

        if line_comment:
            if char == "\n":
                line_comment = False
            index += 1
            continue
        if block_comment:
            if char == "]" and next_char == "]":
                block_comment = False
                index += 2
            else:
                index += 1
            continue
        if quote:
            if char == "\\":
                index += 2
                continue
            if char == quote:
                quote = None
            index += 1
            continue
        if char == "-" and next_char == "-":
            if text[index + 2 : index + 4] == "[[":
                block_comment = True
                index += 4
            else:
                line_comment = True
                index += 2
            continue
        if char in ('"', "'"):
            quote = char
            index += 1
            continue
        if char == opener:
            depth += 1
        elif char == closer:
            depth -= 1
            if depth == 0:
                return text[start : index + 1], index + 1
        index += 1

    raise SourceGenerationError(f"Unclosed {opener!r} at offset {start}")


def split_top_level(content: str) -> List[str]:
    parts: List[str] = []
    start = 0
    brace_depth = bracket_depth = paren_depth = 0
    quote: Optional[str] = None
    line_comment = False
    block_comment = False
    index = 0

    while index < len(content):
        char = content[index]
        next_char = content[index + 1] if index + 1 < len(content) else ""

        if line_comment:
            if char == "\n":
                line_comment = False
            index += 1
            continue
        if block_comment:
            if char == "]" and next_char == "]":
                block_comment = False
                index += 2
            else:
                index += 1
            continue
        if quote:
            if char == "\\":
                index += 2
                continue
            if char == quote:
                quote = None
            index += 1
            continue
        if char == "-" and next_char == "-":
            if content[index + 2 : index + 4] == "[[":
                block_comment = True
                index += 4
            else:
                line_comment = True
                index += 2
            continue
        if char in ('"', "'"):
            quote = char
        elif char == "{":
            brace_depth += 1
        elif char == "}":
            brace_depth -= 1
        elif char == "[":
            bracket_depth += 1
        elif char == "]":
            bracket_depth -= 1
        elif char == "(":
            paren_depth += 1
        elif char == ")":
            paren_depth -= 1
        elif char == "," and brace_depth == bracket_depth == paren_depth == 0:
            parts.append(content[start:index])
            start = index + 1
        index += 1

    parts.append(content[start:])
    return parts


def parse_lua_string_literal(value: str) -> str:
    return json.loads(value)


def parse_ru_locale(path: Path) -> Dict[str, str]:
    translations: Dict[str, str] = {}
    pattern = re.compile(r'^\s*AL\[("(?:\\.|[^"\\])*")\]\s*=\s*("(?:\\.|[^"\\])*")')
    for line in path.read_text(encoding="utf-8").splitlines():
        match = pattern.match(line)
        if match:
            translations[parse_lua_string_literal(match.group(1))] = parse_lua_string_literal(match.group(2))
    return translations


def clean_top_level_part(part: str) -> str:
    previous = None
    current = part
    while previous != current:
        previous = current
        current = re.sub(r"^\s*--[^\n]*(?:\n|$)", "", current)
    return current.strip()


def get_simple_assignment(block: str, field: str) -> Optional[str]:
    pattern = re.compile(rf"^\s*{re.escape(field)}\s*=\s*(.+?),?\s*(?:--[^\n]*)?$", re.MULTILINE)
    match = pattern.search(block)
    return match.group(1).strip().rstrip(",") if match else None


def parse_name_expression(expression: Optional[str]) -> Optional[str]:
    if not expression:
        return None
    match = re.fullmatch(r'AL\[("(?:\\.|[^"\\])*")\]', expression)
    return parse_lua_string_literal(match.group(1)) if match else None


def parse_first_integer(expression: Optional[str]) -> Optional[int]:
    if not expression:
        return None
    match = re.search(r"\d+", expression)
    return int(match.group(0)) if match else None


def make_boss_key(name: str, source_index: int, used: set[str]) -> str:
    base = re.sub(r"[^A-Z0-9]+", "_", name.upper()).strip("_") or "BOSS"
    key = base
    if key in used:
        key = f"{base}_{source_index}"
    used.add(key)
    return key


def parse_instances(data_path: Path, atlas_ids: List[str], ru_locale: Dict[str, str]) -> Dict[str, InstanceData]:
    text = data_path.read_text(encoding="utf-8")
    result: Dict[str, InstanceData] = {}

    for order, instance_key in enumerate(atlas_ids, 1):
        assignment = re.search(rf'data\["{re.escape(instance_key)}"\]\s*=\s*\{{', text)
        if not assignment:
            raise SourceGenerationError(f"AtlasLoot instance table not found: {instance_key}")
        brace_start = text.find("{", assignment.start())
        block, _ = extract_balanced(text, brace_start)

        items_match = re.search(r"\bitems\s*=\s*\{", block)
        if not items_match:
            raise SourceGenerationError(f"AtlasLoot items table not found: {instance_key}")
        items_start = block.find("{", items_match.start())
        items_block, _ = extract_balanced(block, items_start)

        entries: Dict[int, SourceEntry] = {}
        used_keys: set[str] = set()
        for source_index, raw_part in enumerate(split_top_level(items_block[1:-1]), 1):
            part = clean_top_level_part(raw_part)
            if not part.startswith("{"):
                continue

            name_en = parse_name_expression(get_simple_assignment(part, "name"))
            npc_id = parse_first_integer(get_simple_assignment(part, "npcID"))
            atlas_map_boss_id = parse_first_integer(get_simple_assignment(part, "AtlasMapBossID"))
            special_expression = get_simple_assignment(part, "specialType")
            special_type = None
            if special_expression and special_expression.startswith('"'):
                special_type = parse_lua_string_literal(special_expression)

            entry = SourceEntry(
                source_index=source_index,
                name_en=name_en,
                name_ru=ru_locale.get(name_en, name_en) if name_en else None,
                npc_id=npc_id,
                atlas_map_boss_id=atlas_map_boss_id,
                extra_list=bool(re.search(r"^\s*ExtraList\s*=\s*true", part, re.MULTILINE)),
                ignore_as_source=bool(re.search(r"^\s*IgnoreAsSource\s*=\s*true", part, re.MULTILINE)),
                special_type=special_type,
            )
            if entry.is_boss and entry.name_en:
                entry.boss_key = make_boss_key(entry.name_en, source_index, used_keys)
            entries[source_index] = entry

        content_type = get_simple_assignment(block, "ContentType") or ""
        if instance_key == "WorldBossesBC":
            kind = "WORLD"
        elif "RAID" in content_type:
            kind = "RAID"
        else:
            kind = "DUNGEON"

        names = INSTANCE_NAMES.get(instance_key)
        if not names:
            raise SourceGenerationError(f"Display name mapping not found: {instance_key}")
        result[instance_key] = InstanceData(
            key=instance_key,
            order=order * 10,
            kind=kind,
            name_en=names[0],
            name_ru=names[1],
            entries=entries,
        )

    return result


def lua_array(table: Dict[Any, Any]) -> List[Any]:
    values: List[Any] = []
    index = 1
    while index in table:
        values.append(table[index])
        index += 1
    return values


def source_signature(source: Dict[str, Any]) -> Tuple[Tuple[str, Any], ...]:
    return tuple(sorted(source.items()))


def mask_lua_comments(text: str) -> str:
    """Mask comments while preserving offsets used to slice the source text."""
    result = list(text)
    index = 0
    quote: Optional[str] = None

    while index < len(text):
        char = text[index]
        next_char = text[index + 1] if index + 1 < len(text) else ""

        if quote:
            if char == "\\":
                index += 2
                continue
            if char == quote:
                quote = None
            index += 1
            continue

        if char in ('"', "'"):
            quote = char
            index += 1
            continue

        if char == "-" and next_char == "-":
            block_comment = text[index + 2 : index + 4] == "[["
            end_marker = "]]" if block_comment else "\n"
            end = text.find(end_marker, index + (4 if block_comment else 2))
            if end < 0:
                end = len(text)
            else:
                end += 2 if block_comment else 0
            for position in range(index, end):
                if result[position] not in ("\r", "\n"):
                    result[position] = " "
            index = end
            continue

        index += 1

    return "".join(result)


def iter_data_blocks(path: Path) -> Iterable[Tuple[str, str]]:
    text = path.read_text(encoding="utf-8")
    code = mask_lua_comments(text)
    pattern = re.compile(r'data\["((?:\\.|[^"\\])*)"\]\s*=\s*\{')

    for match in pattern.finditer(code):
        brace_start = code.find("{", match.start())
        block, _ = extract_balanced(text, brace_start)
        yield parse_lua_string_literal(f'"{match.group(1)}"'), block


def extract_catalog_item_ids(group: str) -> List[int]:
    item_ids: List[int] = []
    pattern = re.compile(r"^\s*\{\s*\d+\s*,\s*(\d+)(?=\s*[,}])", re.MULTILINE)
    for match in pattern.finditer(mask_lua_comments(group)):
        item_ids.append(int(match.group(1)))
    return item_ids


def is_quest_group(group: str) -> bool:
    code = mask_lua_comments(group)
    return bool(re.search(r'^\s*name\s*=\s*(?:AL|ALIL)\["Quest"\]', code, re.MULTILINE))


def parse_catalog_sources(path: Path, catalog_type: str) -> Dict[int, List[Dict[str, Any]]]:
    result: Dict[int, List[Dict[str, Any]]] = {}

    for _, block in iter_data_blocks(path):
        items_match = re.search(r"^\s*items\s*=\s*\{", mask_lua_comments(block), re.MULTILINE)
        if not items_match:
            continue
        items_start = block.find("{", items_match.start())
        items_block, _ = extract_balanced(block, items_start)

        content_type = get_simple_assignment(mask_lua_comments(block), "ContentType")
        top_level_type: Optional[str] = None
        if catalog_type == "FACTIONS":
            top_level_type = "REPUTATION"
        elif catalog_type == "COLLECTIONS" and content_type == "VENDOR_CONTENT":
            top_level_type = "VENDOR"

        for raw_group in split_top_level(items_block[1:-1]):
            group = clean_top_level_part(raw_group)
            if not group.startswith("{"):
                continue
            source_type = "QUEST" if is_quest_group(group) else top_level_type
            if not source_type:
                continue
            for item_id in extract_catalog_item_ids(group):
                sources = result.setdefault(item_id, [])
                source = {"type": source_type}
                if source_signature(source) not in {source_signature(entry) for entry in sources}:
                    sources.append(source)

    return result


def merge_item_sources(
    base: Dict[int, List[Dict[str, Any]]],
    *additional: Dict[int, List[Dict[str, Any]]],
) -> Dict[int, List[Dict[str, Any]]]:
    result = {item_id: [dict(source) for source in sources] for item_id, sources in base.items()}

    for source_map in additional:
        for item_id, sources in source_map.items():
            merged = result.setdefault(item_id, [])
            signatures = {source_signature(source) for source in merged}
            for source in sources:
                signature = source_signature(source)
                if signature not in signatures:
                    merged.append(dict(source))
                    signatures.add(signature)

    return result


def normalize_source_record(
    record: Dict[Any, Any],
    atlas_ids: List[str],
    instances: Dict[str, InstanceData],
) -> Dict[str, Any]:
    atlas_index = record.get(1)
    source_index = record.get(2)
    source_type = record.get(3, 0)
    recipe_id = record.get(4)

    instance_key = None
    instance = None
    entry = None
    if isinstance(atlas_index, int) and 1 <= atlas_index <= len(atlas_ids):
        instance_key = atlas_ids[atlas_index - 1]
        instance = instances.get(instance_key)
        if instance and isinstance(source_index, int):
            entry = instance.entries.get(source_index)

    if source_type == 1 and instance and entry and entry.is_boss and entry.boss_key:
        return {"type": "BOSS", "instance": instance.key, "boss": entry.boss_key}

    source: Dict[str, Any]
    if source_type == 2:
        source = {"type": "QUEST"}
    elif source_type == 3:
        source = {"type": "VENDOR"}
    elif isinstance(source_type, int) and source_type > 3:
        source = {"type": "CRAFT", "profession": SOURCE_TYPE_NAMES.get(source_type, "Profession")}
        if isinstance(recipe_id, int):
            source["recipeID"] = recipe_id
    elif source_type == 1:
        source = {"type": "OTHER"}
    else:
        source = {"type": "UNKNOWN"}

    if instance_key:
        source["instance"] = instance_key
    if entry and entry.name_en:
        source["name"] = entry.name_en
    return source


def normalize_item_sources(
    item_data: Dict[Any, Any],
    atlas_ids: List[str],
    instances: Dict[str, InstanceData],
) -> Dict[int, List[Dict[str, Any]]]:
    cache: Dict[int, List[Dict[str, Any]]] = {}

    def resolve(item_id: int, stack: set[int]) -> List[Dict[str, Any]]:
        if item_id in cache:
            return cache[item_id]
        if item_id in stack:
            return [{"type": "UNKNOWN"}]
        value = item_data.get(item_id)
        if value is None:
            return []

        stack = set(stack)
        stack.add(item_id)
        sources: List[Dict[str, Any]] = []
        if isinstance(value, int):
            sources.extend(resolve(value, stack))
        elif isinstance(value, dict):
            linked_tokens = value.get(6)
            if isinstance(linked_tokens, dict):
                for linked_item in lua_array(linked_tokens):
                    if isinstance(linked_item, int):
                        sources.extend(resolve(linked_item, stack))

            first = value.get(1)
            if isinstance(first, dict):
                records = [entry for entry in lua_array(value) if isinstance(entry, dict)]
            else:
                records = [value]
            for record in records:
                sources.append(normalize_source_record(record, atlas_ids, instances))

        deduped: List[Dict[str, Any]] = []
        seen = set()
        for source in sources:
            signature = source_signature(source)
            if signature not in seen:
                seen.add(signature)
                deduped.append(source)
        cache[item_id] = deduped
        return deduped

    result: Dict[int, List[Dict[str, Any]]] = {}
    for item_id in sorted(key for key in item_data if isinstance(key, int)):
        sources = resolve(item_id, set())
        if sources:
            result[item_id] = sources
    return result


def read_source_data(path: Path) -> Tuple[List[str], Dict[Any, Any]]:
    text = path.read_text(encoding="utf-8")
    match = re.search(r"local\s+SOURCE_DATA\s*=\s*\{", text)
    if not match:
        raise SourceGenerationError("SOURCE_DATA table not found")
    start = text.find("{", match.start())
    table_text, _ = extract_balanced(text, start)
    parsed = LuaTableParser(table_text).parse()
    atlas_ids = lua_array(parsed.get("AtlasLootIDs", {}))
    item_data = parsed.get("ItemData")
    if not atlas_ids or not isinstance(item_data, dict):
        raise SourceGenerationError("AtlasLoot SOURCE_DATA is missing required tables")
    return atlas_ids, item_data


def read_version(toc_path: Path) -> str:
    match = re.search(r"^## Version:\s*(.+?)\s*$", toc_path.read_text(encoding="utf-8"), re.MULTILINE)
    if not match:
        raise SourceGenerationError(f"Version is missing from {toc_path}")
    return match.group(1)


def validate_license(toc_path: Path, license_path: Path) -> None:
    toc = toc_path.read_text(encoding="utf-8")
    if f"## X-License: {EXPECTED_LICENSE}" not in toc:
        raise SourceGenerationError("AtlasLoot TBC data does not declare GPL v2")
    license_text = license_path.read_text(encoding="utf-8", errors="replace")
    if "GNU GENERAL PUBLIC LICENSE" not in license_text or "Version 2, June 1991" not in license_text:
        raise SourceGenerationError("AtlasLoot GPL v2 license text was not found")


def render_header(source_name: str) -> List[str]:
    return [
        "-- Generated by tools/generate_tbc_sources.py. Do not edit by hand.",
        f"-- Normalized from {source_name}; see Data/TBC/README.md.",
        "local _, Sx = ...",
        "",
        "Sx.SourceData = Sx.SourceData or {}",
        "",
    ]


def render_metadata(
    source_name: str,
    atlasloot_version: str,
    hashes: Dict[str, str],
) -> str:
    lines = render_header(source_name)
    lines.extend(
        [
            "Sx.SourceData.metadata = {",
            f"    version = {PACK_VERSION},",
            '    license = "GPL-2.0",',
            '    spdx = "GPL-2.0-only",',
            f"    provenance = {lua_string(source_name)},",
            f"    upstreamVersion = {lua_string(atlasloot_version)},",
            "    sourceHashes = {",
        ]
    )
    for name in sorted(hashes):
        lines.append(f"        [{lua_string(name)}] = {lua_string(hashes[name])},")
    lines.extend(["    },", "}", ""])
    return "\n".join(lines)


def render_instances(version: str, atlas_ids: List[str], instances: Dict[str, InstanceData]) -> str:
    lines = render_header(version)
    lines.append("Sx.SourceData.instances = {")
    for instance_key in atlas_ids:
        instance = instances[instance_key]
        lines.extend(
            [
                f"    [{lua_string(instance.key)}] = {{",
                f"        name = {{ enUS = {lua_string(instance.name_en)}, ruRU = {lua_string(instance.name_ru)} }},",
                f"        kind = {lua_string(instance.kind)},",
                f"        order = {instance.order},",
                "        bosses = {",
            ]
        )
        for boss_order, boss in enumerate(instance.bosses, 1):
            fields = [
                f"key = {lua_string(boss.boss_key or '')}",
                f"name = {{ enUS = {lua_string(boss.name_en or '')}, ruRU = {lua_string(boss.name_ru or boss.name_en or '')} }}",
                f"order = {boss_order * 10}",
                f"sourceIndex = {boss.source_index}",
            ]
            if boss.npc_id is not None:
                fields.append(f"npcID = {boss.npc_id}")
            lines.append("            { " + ", ".join(fields) + " },")
        lines.extend(["        },", "    },"])
    lines.extend(["}", ""])
    return "\n".join(lines)


def render_source(source: Dict[str, Any]) -> str:
    field_order = ("type", "instance", "boss", "name", "profession", "recipeID")
    fields = []
    for field in field_order:
        if field not in source:
            continue
        value = source[field]
        fields.append(f"{field} = {value if isinstance(value, int) else lua_string(str(value))}")
    return "{ " + ", ".join(fields) + " }"


def render_sources(version: str, by_item: Dict[int, List[Dict[str, Any]]]) -> str:
    lines = render_header(version)
    lines.append("Sx.SourceData.byItem = {")
    for item_id in sorted(by_item):
        sources = by_item[item_id]
        if len(sources) == 1:
            lines.append(f"    [{item_id}] = {{ {render_source(sources[0])} }},")
        else:
            lines.append(f"    [{item_id}] = {{")
            for source in sources:
                lines.append(f"        {render_source(source)},")
            lines.append("    },")
    lines.extend(["}", ""])
    return "\n".join(lines)


def validate_pack(
    atlas_ids: List[str],
    instances: Dict[str, InstanceData],
    by_item: Dict[int, List[Dict[str, Any]]],
) -> None:
    if set(atlas_ids) != set(instances):
        raise SourceGenerationError("Instance/source ID sets do not match")
    for instance in instances.values():
        if not instance.bosses:
            raise SourceGenerationError(f"No bosses were parsed for {instance.key}")

    controls = {
        29076: ("Karazhan", "PRINCE_MALCHEZAAR"),
        29066: ("MagtheridonsLair", "MAGTHERIDON"),
        30125: ("SerpentshrineCavern", "LADY_VASHJ"),
        30126: ("SerpentshrineCavern", "FATHOM_LORD_KARATHRESS"),
    }
    for item_id, expected in controls.items():
        actual = {
            (source.get("instance"), source.get("boss"))
            for source in by_item.get(item_id, [])
            if source.get("type") == "BOSS"
        }
        if expected not in actual:
            raise SourceGenerationError(f"Control source mismatch for item {item_id}: {sorted(actual)}")

    type_controls = {
        29172: "REPUTATION",
        29370: "VENDOR",
        29388: "VENDOR",
        31760: "QUEST",
    }
    for item_id, expected_type in type_controls.items():
        actual_types = {source.get("type") for source in by_item.get(item_id, [])}
        if expected_type not in actual_types:
            raise SourceGenerationError(
                f"Control source type mismatch for item {item_id}: {sorted(actual_types)}"
            )


def write_or_check(path: Path, content: str, check: bool) -> None:
    normalized = content.replace("\r\n", "\n")
    if check:
        if not path.exists() or path.read_text(encoding="utf-8").replace("\r\n", "\n") != normalized:
            raise SourceGenerationError(f"Generated file is stale: {path}")
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(normalized, encoding="utf-8", newline="\n")


def main(argv: Optional[Iterable[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--atlasloot-addons", required=True, type=Path, help="Path to WoW Interface/AddOns")
    parser.add_argument(
        "--output-root",
        type=Path,
        default=Path(__file__).resolve().parents[1],
        help="Sx Upgrades repository root",
    )
    parser.add_argument("--check", action="store_true", help="Verify generated files without rewriting them")
    args = parser.parse_args(list(argv) if argv is not None else None)

    addons = args.atlasloot_addons.resolve()
    source_path = addons / "AtlasLootClassic_Data" / "source-tbc.lua"
    data_path = addons / "AtlasLootClassic_DungeonsAndRaids" / "data-tbc.lua"
    data_toc = addons / "AtlasLootClassic_DungeonsAndRaids" / "AtlasLootClassic_DungeonsAndRaids_TBC.toc"
    source_toc = addons / "AtlasLootClassic_Data" / "AtlasLootClassic_Data_TBC.toc"
    collections_path = addons / "AtlasLootClassic_Collections" / "data-tbc.lua"
    collections_toc = addons / "AtlasLootClassic_Collections" / "AtlasLootClassic_Collections_TBC.toc"
    factions_path = addons / "AtlasLootClassic_Factions" / "data-tbc.lua"
    factions_toc = addons / "AtlasLootClassic_Factions" / "AtlasLootClassic_Factions_TBC.toc"
    ru_locale_path = addons / "AtlasLootClassic_DungeonsAndRaids" / "Locales" / "constants.ru.lua"
    license_path = addons / "AtlasLootClassic" / "LICENSE"

    required = (
        source_path,
        data_path,
        data_toc,
        source_toc,
        collections_path,
        collections_toc,
        factions_path,
        factions_toc,
        ru_locale_path,
        license_path,
    )
    missing = [str(path) for path in required if not path.is_file()]
    if missing:
        raise SourceGenerationError("Required AtlasLoot files are missing:\n" + "\n".join(missing))

    version = read_version(data_toc)
    module_tocs = (source_toc, collections_toc, factions_toc)
    if any(read_version(path) != version for path in module_tocs):
        raise SourceGenerationError("AtlasLoot source module versions differ")
    validate_license(data_toc, license_path)
    for module_toc in module_tocs:
        validate_license(module_toc, license_path)

    atlas_ids, item_data = read_source_data(source_path)
    ru_locale = parse_ru_locale(ru_locale_path)
    instances = parse_instances(data_path, atlas_ids, ru_locale)
    boss_and_craft_sources = normalize_item_sources(item_data, atlas_ids, instances)
    collection_sources = parse_catalog_sources(collections_path, "COLLECTIONS")
    faction_sources = parse_catalog_sources(factions_path, "FACTIONS")
    by_item = merge_item_sources(
        boss_and_craft_sources,
        collection_sources,
        faction_sources,
    )
    validate_pack(atlas_ids, instances, by_item)

    hashes = {
        "AtlasLootClassic_Data/source-tbc.lua": sha256(source_path),
        "AtlasLootClassic_Collections/data-tbc.lua": sha256(collections_path),
        "AtlasLootClassic_DungeonsAndRaids/data-tbc.lua": sha256(data_path),
        "AtlasLootClassic_DungeonsAndRaids/Locales/constants.ru.lua": sha256(ru_locale_path),
        "AtlasLootClassic_Factions/data-tbc.lua": sha256(factions_path),
    }
    source_name = f"AtlasLootClassic TBC {version}"
    output_dir = args.output_root.resolve() / "Data" / "TBC"
    write_or_check(
        output_dir / "Metadata.lua",
        render_metadata(source_name, version, hashes),
        args.check,
    )
    write_or_check(output_dir / "Instances.lua", render_instances(source_name, atlas_ids, instances), args.check)
    write_or_check(output_dir / "Sources.lua", render_sources(source_name, by_item), args.check)

    license_output = output_dir / "COPYING-AtlasLoot-GPL-2.0.txt"
    if args.check:
        if not license_output.exists() or license_output.read_bytes() != license_path.read_bytes():
            raise SourceGenerationError(f"Generated license copy is stale: {license_output}")
    else:
        shutil.copyfile(license_path, license_output)

    boss_count = sum(len(instance.bosses) for instance in instances.values())
    print(
        f"{'Checked' if args.check else 'Generated'} TBC source pack: "
        f"{len(instances)} instances, {boss_count} bosses, {len(by_item)} items, "
        f"AtlasLoot {version}."
    )
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except SourceGenerationError as error:
        print(f"Source generation failed: {error}", file=sys.stderr)
        raise SystemExit(1)
