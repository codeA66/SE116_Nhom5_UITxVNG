"""Dong goi ban web (Godot) de up itch.io.

Lam theo thu tu:
  1. Kiem du file: index.html/js/wasm/pck + extra.pck (preset Web va Web Extra Pack).
  2. Nen san index.pck va extra.pck thanh .br (Brotli). itch gui file .br voi Content-Encoding: br nen trinh duyet
     tu giai nen; web_shell.html uu tien tai .br, neu khong phai du lieu pck that thi tu tai ban .pck thuong.
  3. Ghi dung luong goc cua tung goi vao index.html (FOXY_PACK_SIZES) de thanh tien trinh biet tong.
  4. Bo file thua (extra.html, extra.wasm... sinh ra khi xuat nham Web Extra Pack bang Export Project).
  5. Kiem gioi han itch: moi file <= 200 MB, tong <= 500 MB, <= 1000 file. Vuot thi dung, khong tao zip.

Can lenh `brotli` (Git for Windows co san trong mingw64) hoac goi Python `brotli`.

Cach dung:
    python dev/tools/package_web_itch.py D:/FoxyWeb D:/FoxyWeb_itch.zip
    python dev/tools/package_web_itch.py D:/FoxyWeb D:/FoxyWeb_itch.zip --no-plain   (bo ban .pck thuong)
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile

ITCH_MAX_FILE = 200 * 1024 * 1024
ITCH_MAX_TOTAL = 500 * 1024 * 1024
ITCH_MAX_COUNT = 1000
PACKS = ["index.pck", "extra.pck"]
REQUIRED = ["index.html", "index.js", "index.wasm"] + PACKS
PLACEHOLDER = "/*FOXY_PACK_SIZES*/{}"


def compress_brotli(src: str, dst: str) -> None:
    try:
        import brotli  # type: ignore
        with open(src, "rb") as f_in, open(dst, "wb") as f_out:
            f_out.write(brotli.compress(f_in.read(), quality=9))
        return
    except ImportError:
        pass
    exe = shutil.which("brotli")
    if exe is None:
        sys.exit("Khong tim thay lenh brotli hay goi Python brotli")
    subprocess.run([exe, "-q", "9", "-f", "-o", dst, src], check=True)


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    keep_plain = "--no-plain" not in sys.argv
    if len(args) != 2:
        sys.exit(__doc__)
    src, out_zip = args
    missing = [f for f in REQUIRED if not os.path.isfile(os.path.join(src, f))]
    if missing:
        sys.exit("Thieu file: %s (xuat lai preset Web va Web Extra Pack)" % ", ".join(missing))

    html = open(os.path.join(src, "index.html"), encoding="utf-8").read()
    if PLACEHOLDER not in html:
        sys.exit("index.html khong co %s: preset Web chua dung web_shell.html moi" % PLACEHOLDER)
    sizes = {p: os.path.getsize(os.path.join(src, p)) for p in PACKS}
    html = html.replace(PLACEHOLDER, json.dumps(sizes))

    # Chi lay file cua trang web chinh (index.*) + extra.pck; bo extra.html/js/wasm thua
    entries: dict[str, str] = {}
    for name in sorted(os.listdir(src)):
        path = os.path.join(src, name)
        if not os.path.isfile(path) or name.endswith(".br"):
            continue
        if name.startswith("index.") or name == "extra.pck":
            if name in PACKS and not keep_plain:
                continue
            entries[name] = path

    with tempfile.TemporaryDirectory() as tmp:
        for pack in PACKS:
            dst = os.path.join(tmp, pack + ".br")
            print("Nen %s ..." % pack)
            compress_brotli(os.path.join(src, pack), dst)
            entries[pack + ".br"] = dst
            print("  %s: %.1f MB -> %.1f MB" % (pack, sizes[pack] / 1e6, os.path.getsize(dst) / 1e6))
        html_path = os.path.join(tmp, "index.html")
        with open(html_path, "w", encoding="utf-8", newline="\n") as f:
            f.write(html)
        entries["index.html"] = html_path

        too_big = [n for n, p in entries.items() if os.path.getsize(p) > ITCH_MAX_FILE]
        total = sum(os.path.getsize(p) for p in entries.values())
        if too_big:
            sys.exit("File vuot 200 MB: %s" % ", ".join(too_big))
        if total > ITCH_MAX_TOTAL:
            sys.exit("Tong %.1f MB vuot 500 MB" % (total / 1e6))
        if len(entries) > ITCH_MAX_COUNT:
            sys.exit("Qua 1000 file")
        if os.path.exists(out_zip):
            sys.exit("%s da ton tai, chon ten khac de khong ghi de" % out_zip)
        with zipfile.ZipFile(out_zip, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
            for name, path in sorted(entries.items()):
                # .br da nen san: luu nguyen, nen them chi ton thoi gian
                z.write(path, name, compress_type=zipfile.ZIP_STORED if name.endswith(".br") else zipfile.ZIP_DEFLATED)
    print("Xong: %s (%d file, giai nen %.1f MB, zip %.1f MB)" % (
        out_zip, len(entries), total / 1e6, os.path.getsize(out_zip) / 1e6))
    for name in sorted(entries):
        print("  " + name)


if __name__ == "__main__":
    main()
