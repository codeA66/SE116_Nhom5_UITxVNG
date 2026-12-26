"""Dong goi ban web (Godot) de up itch.io.

Lam theo thu tu:
  1. Kiem du file: index.html/js/wasm + web_packs.json va cac goi do dev/tools/web_packs/split_web_packs.gd chia
     (core.pck tai truoc menu, zone_<khu>.pck tai khi can). Chua chia thi dung, bao lenh can chay.
  2. Mac dinh (itch.io) KHONG nen san: CDN cua itch tu nen gzip .pck luc gui (do 03/12/2026: index.pck 109,5 -> 86,0 MB,
     extra.pck 89,2 -> 72,7 MB). File nen san .br bi itch giai nen luc upload roi gui nguyen ban goc, nen nen san
     tren itch con thiet hon. Host khac khong tu nen: them --gz de nen san .pck.gz, web_shell.html tu giai nen bang
     DecompressionStream; thieu .gz thi trang tu dung ban .pck thuong.
  3. Ghi vao index.html: dung luong tung goi (FOXY_PACK_SIZES), cach chia goi (FOXY_PACKS) va ma phien ban goi
     (FOXY_PACKS_VERSION, bam tu noi dung goi: trang dung ma nay lam ten bo nho dem, ban moi khong dung nham goi cu).
  4. Chen kho shader dich truoc (autoload/web_pack_loader/shader_pool.js) va kem danh sach shader
     (dev/tools/web_shaders/web_shaders.json.gz). Thieu danh sach thi van dong goi, vao khu cham hon.
  5. Chi lay file cua trang chinh (index.*) va cac goi da chia; bo index.pck/extra.pck goc va file thua (extra.html...).
  6. Kiem gioi han itch: moi file <= 200 MB, tong <= 500 MB, <= 1000 file. Vuot thi dung, khong tao zip.

Truoc khi chay: xuat preset Web va Web Extra Pack, roi chia goi:
    Godot --headless --path . -s res://dev/tools/web_packs/split_web_packs.gd -- D:/FoxyWeb

Cach dung:
    python dev/tools/package_web_itch.py D:/FoxyWeb D:/FoxyWeb_itch.zip
    python dev/tools/package_web_itch.py D:/FoxyWeb D:/FoxyWeb_web.zip --gz          (host khac: nen san .pck.gz)
    python dev/tools/package_web_itch.py D:/FoxyWeb D:/FoxyWeb_web.zip --gz --no-plain   (chi giu ban .gz)
"""
import gzip
import hashlib
import json
import os
import shutil
import sys
import tempfile
import zipfile

ITCH_MAX_FILE = 200 * 1024 * 1024
ITCH_MAX_TOTAL = 500 * 1024 * 1024
ITCH_MAX_COUNT = 1000
REQUIRED = ["index.html", "index.js", "index.wasm"]
MANIFEST = "web_packs.json"
PLACEHOLDER = "/*FOXY_PACK_SIZES*/{}"
PACKS_PLACEHOLDER = "/*FOXY_PACKS*/null"
VERSION_PLACEHOLDER = "/*FOXY_PACKS_VERSION*/''"
SHADER_POOL_PLACEHOLDER = "/*FOXY_SHADER_POOL*/"
SHADER_LIST_PLACEHOLDER = "/*FOXY_SHADER_LIST*/''"
PROJECT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SHADER_POOL = os.path.join(PROJECT, "autoload", "web_pack_loader", "shader_pool.js")
SHADER_LIST = os.path.join(PROJECT, "dev", "tools", "web_shaders", "web_shaders.json.gz")


def compress_gzip(src: str, dst: str) -> None:
    # mtime=0: nen lai cung du lieu ra cung file, de so sanh ban dong goi
    with open(src, "rb") as f_in, open(dst, "wb") as raw_out:
        with gzip.GzipFile(filename="", mode="wb", compresslevel=9, fileobj=raw_out, mtime=0) as f_out:
            shutil.copyfileobj(f_in, f_out, 1024 * 1024)


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    precompress = "--gz" in sys.argv
    keep_plain = "--no-plain" not in sys.argv or not precompress
    if len(args) != 2:
        sys.exit(__doc__)
    src, out_zip = args
    manifest_path = os.path.join(src, MANIFEST)
    if not os.path.isfile(manifest_path):
        sys.exit("Thieu %s: chay split_web_packs.gd sau khi xuat (xem dau file nay)" % MANIFEST)
    manifest = json.load(open(manifest_path, encoding="utf-8"))
    packs = [manifest["main"]] + [zone["file"] for zone in manifest["zones"].values()]
    missing = [f for f in REQUIRED + packs if not os.path.isfile(os.path.join(src, f))]
    if missing:
        sys.exit("Thieu file: %s (xuat lai preset Web, Web Extra Pack roi chia goi)" % ", ".join(missing))
    # Goi chia tu ban xuat cu: xuat lai ma quen chia thi goi lech voi index.wasm/index.html
    stale = [p for p in packs if os.path.getmtime(os.path.join(src, p)) < os.path.getmtime(os.path.join(src, "index.pck"))]
    if stale:
        sys.exit("Goi cu hon index.pck (chua chia lai sau lan xuat moi): %s" % ", ".join(stale))

    html = open(os.path.join(src, "index.html"), encoding="utf-8").read()
    for placeholder in (PLACEHOLDER, PACKS_PLACEHOLDER, VERSION_PLACEHOLDER, SHADER_POOL_PLACEHOLDER, SHADER_LIST_PLACEHOLDER):
        if placeholder not in html:
            sys.exit("index.html khong co %s: preset Web chua dung web_shell.html moi" % placeholder)
    sizes = {p: os.path.getsize(os.path.join(src, p)) for p in packs}
    digest = hashlib.sha1()
    has_shader_list = os.path.isfile(SHADER_LIST)
    if not has_shader_list:
        print("CANH BAO: thieu %s, shader se dich luc vao khu (cham). Xem dev/tools/web_shaders/README.md" % SHADER_LIST)
    for hashed in [os.path.join(src, pack) for pack in packs] + ([SHADER_LIST] if has_shader_list else []):
        with open(hashed, "rb") as f:
            for block in iter(lambda: f.read(1024 * 1024), b""):
                digest.update(block)
    version = digest.hexdigest()[:12]

    # Chi lay file cua trang web chinh (index.*, tru index.pck goc) va cac goi da chia
    entries: dict[str, str] = {}
    for name in sorted(os.listdir(src)):
        path = os.path.join(src, name)
        if not os.path.isfile(path) or name.endswith((".br", ".gz")):
            continue
        if (name.startswith("index.") and name != "index.pck") or name in packs:
            if name in packs and not keep_plain:
                continue
            entries[name] = path

    with tempfile.TemporaryDirectory() as tmp:
        for pack in (packs if precompress else []):
            dst = os.path.join(tmp, pack + ".gz")
            print("Nen %s ..." % pack)
            compress_gzip(os.path.join(src, pack), dst)
            entries[pack + ".gz"] = dst
            sizes[pack + ".gz"] = os.path.getsize(dst)
            print("  %s: %.1f MB -> %.1f MB" % (pack, sizes[pack] / 1e6, sizes[pack + ".gz"] / 1e6))
        html = html.replace(PLACEHOLDER, json.dumps(sizes))
        html = html.replace(PACKS_PLACEHOLDER, json.dumps(manifest))
        html = html.replace(VERSION_PLACEHOLDER, json.dumps(version))
        with open(SHADER_POOL, encoding="utf-8") as f:
            html = html.replace(SHADER_POOL_PLACEHOLDER, f.read())
        if has_shader_list:
            html = html.replace(SHADER_LIST_PLACEHOLDER, json.dumps(os.path.basename(SHADER_LIST)))
            entries[os.path.basename(SHADER_LIST)] = SHADER_LIST
        html_path = os.path.join(tmp, "index.html")
        with open(html_path, "w", encoding="utf-8", newline="\n") as f:
            f.write(html)
        entries["index.html"] = html_path

        too_big = [n for n, p in entries.items() if os.path.getsize(p) > ITCH_MAX_FILE]
        file_sizes = {n: os.path.getsize(p) for n, p in entries.items()}
        total = sum(file_sizes.values())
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
                # .gz da nen san: luu nguyen, nen them chi ton thoi gian
                z.write(path, name, compress_type=zipfile.ZIP_STORED if name.endswith(".gz") else zipfile.ZIP_DEFLATED)
    print("Xong: %s (%d file, giai nen %.1f MB, zip %.1f MB, phien ban goi %s)" % (
        out_zip, len(entries), total / 1e6, os.path.getsize(out_zip) / 1e6, version))
    for name in sorted(entries):
        print("  %-34s %7.1f MB" % (name, file_sizes[name] / 1e6))


if __name__ == "__main__":
    main()
