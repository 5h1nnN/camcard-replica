#!/usr/bin/env python3
"""Generate R0 development regression fixtures; never modify the frozen 30-card set."""
import hashlib
import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from generate_business_card_dataset import perspective_coefficients

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "TestData/ReviewRegression"
FONT = Path("/System/Library/Fonts/Supplemental/Arial.ttf")
SIZE = (1400, 1000)
CASES = [
    ("multi", "two_mobile_two_email", [
        "Morgan Reed", "Example Systems Ltd", "Product Manager",
        "Mobile: 13800004401", "Mobile: 13800004402",
        "Office: 021-5555-4400", "Fax: 021-5556-4400",
        "morgan.reed@example.com", "mr.work@example.com",
    ], {"mobile": ["13800004401", "13800004402"], "office": ["021-5555-4400"],
        "fax": ["021-5556-4400"], "emails": ["morgan.reed@example.com", "mr.work@example.com"]}),
    ("inline", "multiple_values_on_one_line", [
        "Avery Stone", "Example Studio", "Product Designer",
        "Mobile: 13800004501 / 13800004502",
        "avery@example.com / avery.work@example.com",
    ], {"mobile": ["13800004501", "13800004502"], "office": [], "fax": [],
        "emails": ["avery@example.com", "avery.work@example.com"]}),
    ("missing", "missing_contact_fields", [
        "Jordan Lee", "Example Consulting", "Technical Advisor",
    ], {"mobile": [], "office": [], "fax": [], "emails": []}),
    ("boundary", "perspective_clutter", [
        "Taylor Quinn", "Example Research Ltd", "Research Manager",
        "Mobile: 13800004601", "taylor@example.com",
    ], {"mobile": ["13800004601"], "office": [], "fax": [], "emails": ["taylor@example.com"]}),
    ("search", "formatted_phone_search", [
        "Riley Chen", "Example Labs", "Engineering Manager",
        "Mobile: +86 138 0000 0030", "riley@example.com",
    ], {"mobile": ["+86 138 0000 0030"], "office": [], "fax": [], "emails": ["riley@example.com"]}),
    ("blank", "no_text_control", [], {"mobile": [], "office": [], "fax": [], "emails": []}),
]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "images").mkdir(exist_ok=True)
    records = []
    thumbnails = []
    for case_id, scenario, lines, contacts in CASES:
        card = Image.new("RGBA", (1050, 600), "white")
        draw = ImageDraw.Draw(card)
        for index, text in enumerate(lines):
            font = ImageFont.truetype(str(FONT), 36 if index == 0 else 30)
            assert draw.textbbox((0, 0), text, font=font)[2] < 950, text
            draw.text((46, 42 + index * 55), text, font=font, fill="#152b43")
        image = Image.new("RGBA", SIZE, "#dce5ed" if lines else "white")
        quadrilateral = None
        if case_id == "boundary":
            draw = ImageDraw.Draw(image)
            draw.rectangle((12, 18, 580, 170), fill="#748a9d")
            draw.ellipse((1190, 360, 1470, 960), fill="#ad683c")
            quadrilateral = [(230, 200), (1190, 145), (1135, 825), (175, 735)]
            layer = card.transform(SIZE, Image.Transform.PERSPECTIVE,
                                   perspective_coefficients(quadrilateral, card.size),
                                   Image.Resampling.BICUBIC)
            image.alpha_composite(layer)
        elif lines:
            image.alpha_composite(card, (175, 200))
        path = OUT / f"images/{case_id}.png"
        image.convert("RGB").save(path)
        record = {
            "id": case_id, "scenario": scenario, "image": f"images/{case_id}.png",
            "rawText": "\n".join(lines), "contacts": contacts,
            "absentFields": ["website", "address"], "expectsText": bool(lines),
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
        }
        if quadrilateral:
            record["quadrilateralTopLeftPixels"] = quadrilateral
        if case_id == "search":
            record["matchingQueries"] = ["13800000030", "138-0000-0030", "8613800000030", "138 0000 0030"]
        records.append(record)
        thumb = image.convert("RGB")
        thumb.thumbnail((420, 300))
        thumbnails.append((case_id, thumb))
    (OUT / "ground_truth.json").write_text(json.dumps({
        "version": "1.0.0", "purpose": "development regression; not a holdout or teacher dataset",
        "syntheticOnly": True, "records": records,
    }, ensure_ascii=False, indent=2) + "\n")
    sheet = Image.new("RGB", (1260, 650), "#edf1f5")
    for index, (name, thumb) in enumerate(thumbnails):
        x, y = index % 3 * 420, index // 3 * 325
        sheet.paste(thumb, (x, y))
        ImageDraw.Draw(sheet).text((x + 10, y + 300), name,
                                 font=ImageFont.truetype(str(FONT), 18), fill="black")
    sheet.save(OUT / "contact_sheet.png")
    files = [OUT / "ground_truth.json", OUT / "contact_sheet.png", *sorted((OUT / "images").glob("*.png"))]
    (OUT / "checksums.sha256").write_text("".join(
        f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.relative_to(OUT)}\n" for p in files))


if __name__ == "__main__":
    main()
