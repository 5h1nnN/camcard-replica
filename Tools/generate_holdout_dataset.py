#!/usr/bin/env python3
"""Freeze new synthetic evaluation inputs before OCR; never tune against results."""
import hashlib
import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont
from generate_business_card_dataset import perspective_coefficients

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "TestData/HoldoutDataset"
FONTS = {
    "hiragino": "/System/Library/Fonts/Hiragino Sans GB.ttc",
    "songti": "/System/Library/Fonts/Supplemental/Songti.ttc",
    "times": "/System/Library/Fonts/Times.ttc",
    "menlo": "/System/Library/Fonts/Menlo.ttc",
}
SPECS = [
    ("ZH01", "zh", "serif", "songti", "none", "许知夏", "澄空示例设计事务所", "品牌顾问"),
    ("EN02", "en", "center", "times", "none", "Rowan Blake", "Cobalt Example Partners", "Operations Lead"),
    ("ZH03", "zh", "portrait", "hiragino", "none", "温屿", "芦岸测试科技有限公司", "系统工程师"),
    ("EN04", "en", "portrait", "menlo", "none", "Ellis Hart", "Acorn Sample Research", "Lab Coordinator"),
    ("ZH05", "zh", "split", "songti", "glare", "程映秋", "青禾示例咨询中心", "商务经理"),
    ("EN06", "en", "dark", "times", "lowlight", "Sage Monroe", "Copper Test Analytics", "Data Scientist"),
    ("BI07", "bilingual", "split", "hiragino", "none", "夏宁 XIA NING", "鹿鸣 Example Studio", "视觉设计师 Visual Designer"),
    ("EN08", "en", "serif", "times", "perspective", "Quinn Mercer", "Juniper Example Systems", "Account Executive"),
    ("ZH09", "zh", "center", "songti", "rotate_minus_12", "沈泊舟", "微澜测试工作室", "技术顾问"),
    ("EN10", "en", "serif", "menlo", "rotate_90", "Finley Brooks", "Pebble Example Works", "Quality Engineer"),
    ("BI11", "bilingual", "portrait", "hiragino", "glare", "尹遥 YIN YAO", "木棉 Sample Labs", "研究主管 Research Lead"),
    ("EN12", "en", "compact", "menlo", "shadow", "Arden Wells", "Delta Test Collective", "Field Specialist"),
    ("ZH13", "zh", "serif", "songti", "none", "周听澜", "水杉示例研究所", "研究助理"),
    ("EN14", "en", "compact", "times", "inline", "Reese Palmer", "Olive Example Consulting", "Client Advisor"),
    ("BL15", "none", "blank", "times", "none", "", "", ""),
    ("BL16", "none", "blank", "times", "dark_blank", "", "", ""),
]


def render(index, spec):
    case_id, language, layout, font_key, interference, name, company, job = spec
    zh = language in ("zh", "bilingual")
    phones = [dict(kind="mobile", value=f"13900007{index:03d}")]
    emails = [dict(kind="work", value=f"eval{index:02d}@example.com")]
    if index in (2, 3, 7, 11, 14):
        phones += [dict(kind="mobile", value=f"13900008{index:03d}"),
                   dict(kind="office", value=f"010-5555-{7000+index}"),
                   dict(kind="fax", value=f"010-5556-{7000+index}")]
        emails.append(dict(kind="personal", value=f"eval{index:02d}.personal@example.com"))
    website = "" if index in (4, 13, 14) else f"https://example.com/evaluation/{index:02d}"
    address = "" if index in (4, 13) else (f"示例市梧桐路 {200+index} 号" if zh else f"{200+index} Sample Road, Demo City")
    if index == 13: phones, emails = [], []
    if layout == "blank": phones, emails, website, address = [], [], "", ""
    fields = dict(name=name, company=company, jobTitle=job, phones=phones, emails=emails,
                  website=website, address=address, notes="")
    size = (820, 1260) if layout == "portrait" else (1260, 820)
    dark = layout == "dark"
    card = Image.new("RGBA", size, "#172a31" if dark else "#fcf9f1")
    draw = ImageDraw.Draw(card)
    ink = "#edf4ee" if dark else "#1a2930"
    accent = "#b86144" if index % 2 else "#306754"
    lines = []

    def text(value, x, y, pt, width, center=False):
        font = ImageFont.truetype(FONTS[font_key], pt)
        while draw.textbbox((0, 0), value, font=font)[2] > width and pt > 20:
            pt -= 1
            font = ImageFont.truetype(FONTS[font_key], pt)
        bbox = draw.textbbox((0, 0), value, font=font)
        assert bbox[2] <= width and y + bbox[3] <= size[1] - 30, (case_id, value)
        if center: x += (width - bbox[2]) / 2
        draw.text((x, y), value, font=font, fill=ink)
        lines.append(value)

    if layout != "blank":
        draw.rectangle((32, 32, size[0]-32, size[1]-32), outline=accent, width=3)
        draw.ellipse((size[0]-150, 65, size[0]-75, 140), fill=accent)
        margin = 64
        width = size[0] - margin*2
        centered = layout == "center"
        text(name, margin, 80, 70, width-110, centered)
        text(company, margin, 190, 41, width, centered)
        text(job, margin, 260, 35, width, centered)
        draw.line((margin, 335, size[0]-margin, 335), fill=accent, width=4)
        entries = []
        labels = {"mobile": "手机" if zh else "Mobile", "office": "座机" if zh else "Office", "fax": "传真" if zh else "Fax"}
        if interference == "inline":
            entries.append("Mobile: " + " / ".join(p["value"] for p in phones if p["kind"] == "mobile"))
            entries += [labels[p["kind"]]+": "+p["value"] for p in phones if p["kind"] != "mobile"]
            entries.append(" / ".join(e["value"] for e in emails))
        else:
            entries += [labels[p["kind"]]+": "+p["value"] for p in phones]
            entries += [e["value"] for e in emails]
        if website: entries.append(("网站: " if zh else "Website: ")+website)
        if address: entries.append(("地址: " if zh else "Address: ")+address)
        if layout == "split":
            split = (len(entries)+1)//2
            for n, entry in enumerate(entries):
                col, row = n//split, n % split
                text(entry, margin+col*(width//2+14), 385+row*80, 33, width//2-28)
        else:
            gap = 76 if layout == "portrait" else min(67, 390//max(1,len(entries)))
            for n, entry in enumerate(entries): text(entry, margin, 380+n*gap, 36, width, centered)

    scene = Image.new("RGBA", (1600, 1600), "#b3bdbe" if interference != "dark_blank" else "#1a2128")
    bg = ImageDraw.Draw(scene)
    for k in range(0, 1600, 90): bg.line((0, k, 1600, k+180), fill="#9daaaa", width=2)
    x, y = (1600-size[0])//2, (1600-size[1])//2
    quad = [(x,y),(x+size[0],y),(x+size[0],y+size[1]),(x,y+size[1])]
    if layout != "blank":
        if interference == "perspective":
            quad = [(240,350),(1400,470),(1270,1210),(155,1090)]
            layer = card.transform(scene.size, Image.Transform.PERSPECTIVE, perspective_coefficients(quad, size), Image.Resampling.BICUBIC)
            scene.alpha_composite(layer)
        else: scene.alpha_composite(card, (x,y))
    if interference in ("rotate_minus_12", "rotate_90"):
        angle = -12 if interference == "rotate_minus_12" else 90
        scene = scene.rotate(angle, resample=Image.Resampling.BICUBIC, fillcolor="#b3bdbe")
        a = math.radians(angle)
        quad = [(round(800+math.cos(a)*(px-800)+math.sin(a)*(py-800),3),
                 round(800-math.sin(a)*(px-800)+math.cos(a)*(py-800),3)) for px,py in quad]
    if interference == "glare":
        glare = Image.new("RGBA",scene.size)
        g = ImageDraw.Draw(glare)
        g.ellipse((720,300,1360,1100),fill=(255,255,255,125))
        scene = Image.alpha_composite(scene,glare.filter(ImageFilter.GaussianBlur(80)))
    if interference == "lowlight": scene = ImageEnhance.Brightness(scene).enhance(0.37)
    if interference == "shadow":
        shadow = Image.new("RGBA",scene.size)
        ImageDraw.Draw(shadow).polygon([(100,200),(550,100),(1400,1400),(1000,1550)],fill=(0,0,0,95))
        scene = Image.alpha_composite(scene,shadow.filter(ImageFilter.GaussianBlur(35)))
    return scene.convert("RGB"), dict(id=case_id, language=language, layout=layout, font=font_key,
        interference=interference, image=f"images/{case_id}.png", expected=fields,
        expectedText="\n".join(lines), expectsText=bool(lines), quadrilateralTopLeftPixels=quad if lines else None,
        originalComparison={"status":"notMeasured","reason":"No teacher-locked same-iPhone reference available"})


def main():
    if (OUT/"freeze.json").exists(): raise SystemExit("Frozen holdout exists; never overwrite it after evaluation.")
    (OUT/"images").mkdir(parents=True,exist_ok=True)
    records, thumbs = [], []
    for index,spec in enumerate(SPECS,1):
        image,record=render(index,spec)
        path=OUT/record["image"];image.save(path)
        record["sha256"]=hashlib.sha256(path.read_bytes()).hexdigest()
        records.append(record)
        image.thumbnail((320,320));thumbs.append((record["id"],image))
    manifest={"version":"1.0.0","purpose":"Frozen synthetic holdout; not teacher data; no tuning after evaluation",
              "syntheticOnly":True,"seededOn":"2026-12-09","records":records}
    path=OUT/"ground_truth.json";path.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+"\n")
    sheet=Image.new("RGB",(1280,1400),"#eef1f3")
    for n,(label,image) in enumerate(thumbs):
        x,y=n%4*320,n//4*350;sheet.paste(image,(x,y))
        ImageDraw.Draw(sheet).text((x+12,y+320),label,font=ImageFont.truetype(FONTS["menlo"],20),fill="black")
    sheet.save(OUT/"contact_sheet.png")
    hashes={str(p.relative_to(OUT)):hashlib.sha256(p.read_bytes()).hexdigest()
            for p in [path,OUT/"contact_sheet.png",*sorted((OUT/"images").glob("*.png"))]}
    (OUT/"freeze.json").write_text(json.dumps({"frozenBeforeOCR":True,"date":"2026-12-09","files":hashes,
        "fontSHA256":{k:hashlib.sha256(Path(v).read_bytes()).hexdigest() for k,v in FONTS.items()}},indent=2)+"\n")
    print("Frozen",len(records),"inputs. Ground truth SHA256:",hashes["ground_truth.json"])


if __name__=="__main__":main()
