"""Inventory Retiro walks and prepare reviewed sheets with the shared importer."""

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys

from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
CHARACTERS = ROOT / "prototypes/godot-shared/characters"
EVIDENCE = ROOT / "output/retreat-diagonal-walk"
RESIDENTS = "runara tarak varnoth agga blepp frub kilnip laylee mumpo myla rix zark".split()
DIAGONALS = ("ne", "se", "sw", "nw")
MIRRORED = {"ne": "nw", "se": "sw"}
PAIRED_VIEWS = {"front": ("se", "sw"), "rear": ("ne", "nw")}


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def is_ready(definition):
    frames = definition.get("frames", [])
    return len(frames) == 8 and all(
        (ROOT / (frame if isinstance(frame, str) else frame["file"])).is_file()
        for frame in frames
    )


def inventory():
    definitions = CHARACTERS / "definitions"
    walks = {character: {} for character in RESIDENTS}
    for path in (definitions / "animations").glob("sw-*.json"):
        animation = read_json(path)
        name = animation["character"].removeprefix("sw-")
        if name in walks and animation["action"] == "walk" and is_ready(animation):
            entries = walks[name]
            entries[animation["direction"]] = animation["id"]
            for alias, reflected in animation.get("directionAliases", {}).items():
                entries[alias] = {"from": animation["direction"], "reflected": reflected}
    report = {}
    for name in RESIDENTS:
        body = read_json(definitions / "characters" / f"sw-{name}.json")
        report[name] = {
            "reference": body["source"]["baseFile"],
            "installed": walks[name],
            "missingDiagonals": [direction for direction in DIAGONALS if direction not in walks[name]],
        }
    return report


def contact_sheet(source, destination):
    with Image.open(source) as image:
        sheet = image.convert("RGBA")
    cell_width, cell_height = sheet.width / 4, sheet.height / 2
    contact = Image.new("RGBA", (960, 660), (45, 70, 95, 255))
    labels = ImageDraw.Draw(contact)
    for index in range(8):
        x, y = index % 4, index // 4
        tile = sheet.crop(tuple(map(round, (
            x * cell_width, y * cell_height, (x + 1) * cell_width, (y + 1) * cell_height,
        ))))
        tile.thumbnail((232, 300))
        contact.alpha_composite(tile, (x * 240 + (240 - tile.width) // 2, y * 330 + 6))
        labels.text((x * 240 + 10, y * 330 + 308), str(index + 1), fill="white")
    destination.parent.mkdir(parents=True, exist_ok=True)
    contact.convert("RGB").save(destination, quality=92)


def remove_neutral_matte(source):
    """Clear the pale matte connected to the outside of a warm painted atlas."""
    digest = hashlib.sha256(source.read_bytes()).hexdigest()
    directory = EVIDENCE / "sources"
    original = directory / f"{digest}.png"
    cleaned = directory / f"{digest}-neutral-matte.png"
    if not cleaned.is_file():
        directory.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, original)
        with Image.open(original) as image:
            sheet = image.convert("RGBA")
        mask = Image.new("L", sheet.size)
        pixels = sheet.get_flattened_data() if hasattr(sheet, "get_flattened_data") else sheet.getdata()
        mask.putdata([
            255 if a < 110 or (min(r, g, b) >= 145 and max(r, g, b) - min(r, g, b) <= 24) else 0
            for r, g, b, a in pixels
        ])
        width, height = mask.size
        padded = Image.new("L", (width + 2, height + 2), 255)
        padded.paste(mask, (1, 1))
        ImageDraw.floodfill(padded, (0, 0), 127)
        background = padded.crop((1, 1, width + 1, height + 1)).point(
            lambda value: 255 if value == 127 else 0
        )
        alpha = sheet.getchannel("A")
        alpha.paste(0, mask=background)
        sheet.putalpha(alpha)
        sheet.save(cleaned)
    return cleaned, digest


def split_pair(source, pair):
    digest = hashlib.sha256(source.read_bytes()).hexdigest()
    directory = EVIDENCE / "sources"
    directory.mkdir(parents=True, exist_ok=True)
    original = directory / f"{digest}.png"
    if not original.is_file():
        shutil.copyfile(source, original)
    with Image.open(original) as sheet:
        width, height = sheet.size
        middle = round(height / 2)
        for direction, bounds in zip(PAIRED_VIEWS[pair], ((0, 0, width, middle), (0, middle, width, height))):
            part = directory / f"{digest}-{direction}.png"
            if not part.is_file():
                sheet.crop(bounds).save(part)
            yield direction, part


def stage(name, direction, sheet, inspect_only, silhouette_alpha, neutral_matte, minimum_visible):
    animation_id = f"sw-{name}-retreat-walk-{direction}"
    sheet = sheet.resolve(strict=True)
    raw_digest = None
    if neutral_matte:
        sheet, raw_digest = remove_neutral_matte(sheet)
    digest = hashlib.sha256(sheet.read_bytes()).hexdigest()
    contact = EVIDENCE / "contacts" / f"{animation_id}-{digest[:12]}.jpg"
    if not contact.is_file():
        contact_sheet(sheet, contact)
    if inspect_only:
        return
    for folder in ("definitions/animations", "drafts"):
        path = CHARACTERS / folder / f"{animation_id}.json"
        if path.is_file():
            definition = read_json(path)
            production = definition["production"]
            if (is_ready(definition) and production.get("originalSha256") == digest
                    and production.get("silhouetteAlpha", 24) == silhouette_alpha):
                print(f"{animation_id}: sheet already extracted")
                return
    body = read_json(CHARACTERS / "definitions/characters" / f"sw-{name}.json")
    template = read_json(CHARACTERS / "definitions/animations" / f"sw-{name}-walk-rear.json")
    default_visible = template["production"]["minimumVisibleStandingPixels"]
    definition = {key: template[key] for key in (
        "version", "kind", "character", "campaign", "anatomy", "action", "fps",
        "loop", "dependencies", "compatibility",
    )}
    definition.update(
        id=animation_id,
        direction=direction,
        production={
            "method": "ImageGen with the original campaign character as identity reference",
            "reference": body["source"]["baseFile"],
            "minimumVisibleStandingPixels": minimum_visible if minimum_visible is not None else default_visible,
            "tightCanvas": True,
            "silhouetteAlpha": silhouette_alpha,
        },
        review={"technical": "pending", "visual": "native review pending", "userAcceptance": "pending"},
    )
    if name == "kilnip" and direction in MIRRORED:
        alias = MIRRORED[direction]
        definition["directionAliases"] = {alias: True}
        definition["directionPhaseOffsets"] = {alias: 4}
    if raw_digest:
        definition["production"]["rawSheetSha256"] = raw_digest
    write_json(CHARACTERS / "drafts" / f"{animation_id}.json", definition)
    subprocess.run(
        [sys.executable, str(ROOT / "scripts/import-stormwreck-motion-detail.py"),
         animation_id, str(sheet), "--format", "webp"],
        cwd=ROOT, check=True,
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--resident", choices=RESIDENTS)
    views = parser.add_mutually_exclusive_group()
    views.add_argument("--direction", choices=DIAGONALS)
    views.add_argument("--paired", choices=PAIRED_VIEWS, help="split a 4 × 4 sheet into two 4 × 2 views")
    parser.add_argument("--sheet", type=Path)
    parser.add_argument("--extract-reviewed", action="store_true",
                        help="extract a visually checked sheet into a draft with the shared importer")
    parser.add_argument("--silhouette-alpha", type=int, default=24, choices=range(24, 249),
                        metavar="24–248", help="separate the body from a faint alpha matte")
    parser.add_argument("--neutral-matte", action="store_true",
                        help="clear a light neutral background connected to the sheet border")
    parser.add_argument("--minimum-visible-pixels", type=int,
                        help="set the measured minimum for a specifically reviewed shorter pose")
    options = parser.parse_args()
    write_json(EVIDENCE / "inventory.json", inventory())
    if options.sheet:
        if not (options.resident and (options.direction or options.paired)):
            parser.error("--sheet needs --resident and either --direction or --paired")
        sheets = split_pair(options.sheet, options.paired) if options.paired else [(options.direction, options.sheet)]
        for direction, sheet in sheets:
            stage(options.resident, direction, sheet, not options.extract_reviewed,
                  options.silhouette_alpha, options.neutral_matte, options.minimum_visible_pixels)
    print(EVIDENCE / "inventory.json")


if __name__ == "__main__":
    main()
