"""Extract and register individual frames from reviewed Stormwreck rowing sheets."""

import argparse
import hashlib
import json
from pathlib import Path
from statistics import median

from PIL import Image, ImageChops


ROOT = Path(__file__).resolve().parents[1]
DEFINITIONS = ROOT / "prototypes/godot-shared/characters/definitions/animations"
ART = ROOT / "campaigns/stormwreck-isle/public/art/characters/rowing-v1"
DIRECTIONS = ("w", "nw", "n", "ne", "e", "se", "s", "sw")
CANVAS = (416, 320)
PELVIS = (208, 188)
OUTPUT_SCALE = 0.6


def relative(path):
    return path.resolve().relative_to(ROOT).as_posix()


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def boot_reference(image):
    """Find a repeatable reference near the soles for frame registration."""
    mask = image.getchannel("A").point(lambda a: 255 if a >= 96 else 0)
    bounds = mask.getbbox()
    if bounds is None:
        raise ValueError("Empty sprite")
    _, top, _, bottom = bounds
    band_top = bottom - round((bottom - top) * 0.11)
    band = mask.crop((0, band_top, mask.width, bottom))
    pixels = band.load()
    boot_x = [x for x in range(band.width) for y in range(band.height) if pixels[x, y]]
    return (sum(boot_x) / len(boot_x), bottom), bottom - top


def extract_sheet(path):
    with Image.open(path) as original:
        if "A" not in original.getbands() and "transparency" not in original.info:
            raise ValueError(f"{path.name}: needs a transparent original")
        sheet = original.convert("RGBA")
    frames = []
    for index in range(8):
        row, column = divmod(index, 4)
        cell = sheet.crop((column * sheet.width // 4, row * sheet.height // 2,
                           (column + 1) * sheet.width // 4, (row + 1) * sheet.height // 2))
        # Drop nearly invisible keying residue, keeping the antialiased edge.
        alpha = cell.getchannel("A").point(lambda a: a if a >= 12 else 0)
        bounds = alpha.point(lambda a: 255 if a >= 96 else 0).getbbox()
        if not bounds or min(bounds[0], bounds[1], cell.width - bounds[2], cell.height - bounds[3]) < 2:
            raise ValueError(f"{path.name}: frame {index + 1} is empty, crosses the cell, or touches its edge")
        cell.putalpha(alpha)
        frames.append(Image.composite(cell, Image.new("RGBA", cell.size), alpha.point(lambda a: 255 if a else 0)))
    return frames


def register_clip(actor, direction, path, source_note):
    headroom = 12 if actor == "mia" else 0
    canvas = (CANVAS[0], CANVAS[1] + headroom)
    pelvis = (PELVIS[0], PELVIS[1] + headroom)
    seated = load_json(DEFINITIONS / f"sw-{actor}-seat-{direction}.json")
    with Image.open(ROOT / seated["frames"][0]) as reference:
        seat = reference.convert("RGBA")
    (seat_x, seat_y), seat_height = boot_reference(seat)
    pelvis_x, pelvis_y = (ratio * size for ratio, size in zip(seated["pivot"], seat.size))
    target_boot = (pelvis[0] + (seat_x - pelvis_x) * OUTPUT_SCALE,
                   pelvis[1] + (seat_y - pelvis_y) * OUTPUT_SCALE)
    frames = extract_sheet(path)
    measured = [boot_reference(frame) for frame in frames]
    ratio = OUTPUT_SCALE * seat_height / median(height for _, height in measured)
    result = []
    extents = []
    for frame, (boot, _) in zip(frames, measured):
        scaled = frame.resize(tuple(round(value * ratio) for value in frame.size), Image.Resampling.LANCZOS)
        offset = tuple(round(goal - value * ratio) for goal, value in zip(target_boot, boot))
        bounds = scaled.getchannel("A").getbbox()
        outline = tuple(edge + offset[index % 2] for index, edge in enumerate(bounds))
        if min(outline[0], outline[1], canvas[0] - outline[2], canvas[1] - outline[3]) < 2:
            raise ValueError(f"{path.name}: calibrated frame would be clipped")
        registered = Image.new("RGBA", canvas)
        registered.alpha_composite(scaled, offset)
        result.append(registered)
        extents.append(outline)
    if len({hashlib.sha256(frame.tobytes()).digest() for frame in result}) != 8:
        raise ValueError(f"{path.name}: duplicate registered frames")

    animation_id = f"sw-{actor}-row-{direction}"
    target = ART / actor / direction
    target.mkdir(parents=True, exist_ok=True)
    outputs = []
    for index, frame in enumerate(result, start=1):
        output = target / f"{index:02}.webp"
        try:
            with Image.open(output) as previous:
                unchanged = previous.size == frame.size and not ImageChops.difference(
                    frame, previous.convert("RGBA")).getbbox(alpha_only=False)
        except OSError:
            unchanged = False
        if not unchanged:
            frame.save(output, lossless=True, quality=65, method=3, exact=True)
        with Image.open(output) as decoded:
            if ImageChops.difference(frame, decoded.convert("RGBA")).getbbox(alpha_only=False):
                raise ValueError(f"The lossless export changed pixels in {output}")
        outputs.append(relative(output))
    sole_x, sole_y = (ratio * size for ratio, size in zip(seated["soleContact"], seat.size))
    definition = {
        "version": 1, "kind": "animation", "id": animation_id, "campaign": "stormwreck-isle",
        "character": actor, "anatomy": seated["anatomy"], "action": "row",
        "direction": direction, "frames": outputs, "fps": 8, "loop": True,
        "referenceHeight": round(seated["referenceHeight"] * OUTPUT_SCALE),
        "pivot": [p / size for p, size in zip(pelvis, canvas)],
        "soleContact": [(pelvis[0] + (sole_x - pelvis_x) * OUTPUT_SCALE) / canvas[0],
                        (pelvis[1] + (sole_y - pelvis_y) * OUTPUT_SCALE) / canvas[1]],
        "compatibility": {"anchor": "pelvis sobre bancada; las suelas se registran contra el asiento oficial",
                          "embeddedSlotsRetained": True, "oars": "propiedad de la escena"},
        "production": {"reference": seated["frames"][0], "original": relative(path),
                       "originalSHA256": digest(path), "provenance": source_note,
                       "method": "recorte, limpieza de alfa, registro, WebP sin pérdida"},
        "review": {"userAcceptance": "pending", "visual": "candidate"},
    }
    write_json(DEFINITIONS / f"{animation_id}.json", definition)
    return {"id": animation_id, **definition["production"], "visibleBounds": extents,
            "frames": [{"file": name, "sha256": digest(ROOT / name)} for name in outputs]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path, help="JSON with actor, direction, path and provenance for each approved source")
    args = parser.parse_args()
    sources = load_json(args.manifest)
    records = []
    for entry in sources:
        try:
            if entry["actor"] not in ("maria", "mia", "mike") or entry["direction"] not in DIRECTIONS:
                raise ValueError("Unexpected character or direction")
            records.append(register_clip(entry["actor"], entry["direction"], ROOT / entry["path"], entry["provenance"]))
            print(records[-1]["id"], "8 frames", flush=True)
        except ValueError as error:
            parser.exit(1, f"{error}\n")
    write_json(ART / "SOURCE_MANIFEST.json", records)


if __name__ == "__main__":
    main()
