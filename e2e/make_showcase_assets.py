"""Sample images for demo data (clearly marked SAMPLE): driver documents, receipt, car invoice."""
import pathlib
from PIL import Image, ImageDraw, ImageFont

root = pathlib.Path(__file__).resolve().parent
out = root / "showcase-assets"
fonts = root.parent / "app" / "assets" / "fonts"
font = lambda size, bold=False: ImageFont.truetype(str(fonts / ("NotoSans-Bold.ttf" if bold else "NotoSans-Regular.ttf")), size)

def doc(name: str, title: str, color: str):
    im = Image.new("RGB", (1000, 640), "#f4f1ea")
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((20, 20, 980, 620), 28, outline=color, width=6)
    d.rectangle((20, 20, 980, 110), fill=color)
    d.text((50, 38), title, font=font(40, True), fill="white")
    d.rounded_rectangle((60, 150, 330, 500), 16, fill="#d9d4c7")
    d.text((120, 300), "ФОТО", font=font(36, True), fill="#8b8579")
    for i, w in enumerate([560, 480, 520, 380, 440]):
        d.rounded_rectangle((380, 160 + i * 70, 380 + w, 190 + i * 70), 10, fill="#d9d4c7")
    d.text((380, 530), "ОБРАЗЕЦ · SAMPLE · демо-данные", font=font(30, True), fill="#c62828")
    im.save(out / name, quality=85)

doc("id_card.jpg", "Удостоверение личности", "#1565c0")
doc("license.jpg", "Водительское удостоверение", "#2e7d32")
doc("tractor.jpg", "Техпаспорт тягача", "#6a1b9a")
doc("trailer.jpg", "Техпаспорт прицепа", "#00838f")
doc("owner.jpg", "Документ владельца ТС", "#455a64")
doc("permit.jpg", "Допуск / страховка", "#ef6c00")

im = Image.new("RGB", (640, 1000), "white")
d = ImageDraw.Draw(im)
d.rectangle((0, 0, 640, 140), fill="#e53935")
d.text((40, 45), "Перевод выполнен", font=font(44, True), fill="white")
rows = [("Сумма", "5 000 ₸"), ("Получатель", "ТОО «Демо Логистик»"), ("Комментарий", "Заказ №1003"), ("Дата", "01.12.2026 11:42")]
for i, (k, v) in enumerate(rows):
    d.text((40, 200 + i * 110), k, font=font(28), fill="#757575")
    d.text((40, 240 + i * 110), v, font=font(36, True), fill="#212121")
d.text((40, 880), "ОБРАЗЕЦ ЧЕКА · SAMPLE", font=font(32, True), fill="#c62828")
im.save(out / "receipt.jpg", quality=85)

im = Image.new("RGB", (800, 1000), "white")
d = ImageDraw.Draw(im)
d.text((50, 50), "INVOICE / Инвойс", font=font(48, True), fill="#212121")
for i in range(9):
    d.rectangle((50, 180 + i * 60, 750, 182 + i * 60), fill="#bdbdbd")
d.text((50, 760), "VIN, модель, цвет — см. карточку авто", font=font(26), fill="#424242")
d.text((50, 900), "ОБРАЗЕЦ · SAMPLE", font=font(34, True), fill="#c62828")
im.save(out / "invoice.jpg", quality=85)
print("assets:", sorted(p.name for p in out.iterdir()))
