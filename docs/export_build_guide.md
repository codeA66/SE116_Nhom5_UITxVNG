# Hướng dẫn build bản phát hành (Web + Windows + macOS) — AI BẮT BUỘC đọc trước khi export

Đọc kèm [export_release_rules.md](export_release_rules.md) (luật code cho bản release, lỗi chỉ có ở bản export).
File này là **quy trình build và đóng gói** để người dùng up lên itch.io. Làm đúng thứ tự, không bỏ bước.

## 0. Trước khi build

1. **Godot phải đang tắt** (`tasklist | grep -i godot` không ra gì). Editor đang mở sẽ ghi đè file và làm hỏng bản xuất.
2. Đứng ở nhánh `main`, đã `git pull`. `git status` chỉ được còn file người dùng cho phép để ngoài. File `.tres` do
   editor tự lưu lại (chỉ thêm `uid`, đảo thứ tự khối) thì hỏi người dùng rồi `git restore`, không build kèm thay đổi lạ.
3. Đặt số phiên bản `vN` tăng dần (bản trước là bao nhiêu thì xem tên file cũ trên ổ D). Mọi thư mục/zip của lần build
   này mang đuôi `_vN`, **không xuất đè vào thư mục cũ** (file thừa của bản cũ sẽ lẫn vào gói).
4. Bản build cũ: hỏi người dùng trước khi xoá. AI có thể bị chặn xoá thư mục ở ổ D, khi đó đưa lệnh PowerShell để
   người dùng tự chạy.

## 1. Xuất 4 preset (Godot 4.7.2, chạy headless)

```bash
G="/c/Program Files/Godot/Godot.exe.exe"
"$G" --headless --path . --export-release "Web"             D:/FoxyWeb_vN/index.html
"$G" --headless --path . --export-release "Web Extra Pack"  D:/FoxyWeb_vN/extra.html
"$G" --headless --path . --export-release "Windows Desktop" D:/FoxyWin_vN/Foxy.exe
"$G" --headless --path . --export-release "macOS"           D:/FoxyMac_vN/Foxy.zip
```

- Mỗi lệnh phải thoát mã 0. Ghi log ra file rồi lọc `ERROR`.
- Bỏ qua được: `RID allocations ... leaked at exit`, `resources still in use at exit`, `Pages in use exist at exit`
  (rác lúc tắt engine headless).
- macOS báo `CodeSign: Invalid executable file` / `MachO: File is not a valid MachO binary` khi xuất trên Windows: bản Mac
  **chưa ký**, vẫn có file zip. Phải báo người dùng: người chơi Mac mở bằng chuột phải > Open hoặc System Settings >
  Privacy & Security > Open Anyway. Chưa có máy Mac thì nói rõ là chưa chạy thử.
- Preset Web dùng template tự build `D:/GodotData/web_template_foxy/web_nothreads_release.zip` (engine vá
  `KHR_parallel_shader_compile`, cách build ở `build_web.sh` cùng thư mục). Không đổi sang template mặc định, không bật
  đa luồng (đã thử, chậm hơn).

## 2. Web: chia gói → kiểm tra → đóng gói itch

```bash
# Chia index.pck + extra.pck thành core.pck + zone_<gói>.pck, ghi web_packs.json
"$G" --headless --path . -s res://dev/tools/web_packs/split_web_packs.gd -- D:/FoxyWeb_vN

# Kiểm tra như người chơi mới vào (APPDATA tạm để không đụng save thật)
APPDATA="<thư mục tạm>" "$G" --headless --main-pack D:/FoxyWeb_vN/core.pck \
  -s "<đường dẫn tuyệt đối>/dev/tools/web_packs/verify_web_packs.gd" -- D:/FoxyWeb_vN
# Phải in RESULT fails=0. Ngoại lệ đã biết:
#   - "ice: có scene chính ''" khi Khu Băng chưa gắn scene_path (hub chưa cho vào khu đó).
#   - "tutorial: có scene chính ''": tutorial không nằm trong zone_registry nên script không tìm scene chính
#     (tài nguyên trong gói vẫn được nạp thử).
# Lỗi khác thì DỪNG, không đóng gói.

python dev/tools/package_web_itch.py D:/FoxyWeb_vN D:/FoxyWeb_itch_vN.zip
```

Cách chia gói (cấu hình ở `dev/tools/web_packs/web_pack_layout.tres`, luật ở đầu `web_pack_splitter.gd`):
- Khu nặng khai trong `zone_stages` thì mỗi chặng một gói: Khu Gió là `wind_1`, `wind_2`, `wind_3` (ba tầng) và `wind_4`
  (sân boss cuối). Vào chặng nào chỉ chờ gói của chặng đó và các gói nó cần (`requires`, tool tự tính), phần sau tải ngầm.
  Đo 27/12/2026: vào tầng 1 tải 12,4 MB thay vì 75,6 MB.
- Tài nguyên không ai dùng (boss chưa đặt vào map...) không đưa lên web, tool in số file và dung lượng bị bỏ. Đặt vào map
  hoặc trỏ tới bằng đường dẫn chữ trong script / `.tres` / `.tscn` là tự có lại. File chỉ nhắc đường dẫn để so tên thì
  khai trong `name_only_files`.
- Scene ngoài khu mà dùng đồ của khu (đấu trường chơi mạng mở từ menu) khai trong `outside_scenes`, và nơi mở scene phải
  chờ `WebPackLoader.ensure_for(<scene>)`. Quên thì trên web sân thiếu sàn, tường, còn editor vẫn chạy bình thường.
- Dung lượng để so khi build lại: `core.pck` 49,4 MB (27/12/2026, trước đó 72,6 MB). Tăng vọt thì xem file nào vừa bị kéo vào.

- `package_web_itch.py` tự kiểm giới hạn itch (mỗi file ≤ 200 MB, tổng ≤ 500 MB, ≤ 1000 file) và ghi mã phiên bản gói
  vào `index.html`.
- Kiểm tra zip đúng code mới: giải nén `core.pck` ra thư mục tạm, `grep -a` tên một file/hàm vừa thêm trong lần này.

## 3. Windows: chạy thử rồi nén

```bash
APPDATA="<thư mục tạm>" timeout 25 D:/FoxyWin_vN/Foxy.exe --headless --quit-after 600   # không được có ERROR/SCRIPT
powershell -NoProfile -Command "Compress-Archive -Path D:\FoxyWin_vN\* -DestinationPath D:\FoxyWin_vN.zip -Force"
```

## 4. Giao cho người dùng

- File để up: `D:\FoxyWeb_itch_vN.zip`, `D:\FoxyWin_vN.zip`, `D:\FoxyMac_vN\Foxy.zip` (ghi dung lượng từng file).
- Báo đúng những gì đã kiểm và **chưa kiểm** (chưa chơi có hình, chưa thử điện thoại thật / Safari / Mac).
- Thư mục trung gian `D:\FoxyWeb_vN`, `D:\FoxyWin_vN` để người dùng xoá sau khi up (đưa lệnh PowerShell).
- Xoá thư mục tạm (APPDATA tạm, file giải nén để kiểm) ngay khi xong.

## Build tự động trên CI (từ 21/12/2026)

Mỗi lần push hoặc merge vào `main`, `.github/workflows/ci.yml` chạy test rồi build bản web và bản Windows:
- **Bản web:** job `build-web` làm lại đúng mục 1–2 ở trên trên máy Linux: xuất preset, chia gói, kiểm tra, đóng gói.
- **Bản Windows:** job `build-windows`.

Sau đó job `deploy-itch-test` up cả hai lên **trang itch nháp** `ledangquangtht/nhom5-foxy-of-the-year`, kênh `web` và
`windows`. Lên **trang chính** `ledangquangtht/nhom5-foxy-of-the-year-window`:
- Vào tab Actions → "Phát hành lên itch" → Run workflow (`release_itch.yml`).
- Workflow up đúng các file đã lên trang nháp, không build lại.
- File build chỉ giữ 14 ngày. Quá hạn thì chạy tay CI trên `main` trước.

Cấu hình:
- **Secret `BUTLER_API_KEY`:** API key của itch, đặt trong GitHub → Settings → Secrets and variables → Actions.
- **Template web:** máy CI không có ổ D, nên CI tải template từ GitHub Releases, tag `web-template-foxy-v1`.
  - Build template mới: up file lên Releases với tag mới.
  - Sửa `WEB_TEMPLATE_TAG` trong `ci.yml` cho khớp tag mới.
- **Script up:** dùng chung `dev/ci/itch_push.sh`, gọi butler, công cụ chính thức của itch.
- **Lần up đầu lên mỗi trang:** vào trang Edit của itch, tick "This file will be played in the browser" cho upload
  kênh `web`. Xoá upload cũ up tay để trang không có 2 bản.
- Bản macOS chưa build tự động. Cần thì build tay theo mục 1.

## 5. Lỗi đã biết của bản web (kiểm lại mỗi lần build)

1. **Điện thoại vẫn chạy bản cũ sau khi up bản mới (12/12/2026, CHƯA SỬA).** `autoload/web_pack_loader/web_shell.html`
   tải gói bằng `fetch(url)` với tên file không đổi (`core.pck`...) và không bỏ qua bộ nhớ đệm HTTP, nên trình duyệt có
   thể trả gói cũ rồi trang cất gói cũ đó dưới mã phiên bản mới. Hướng sửa: gắn `?v=<FOXY_PACKS_VERSION>` và
   `cache: 'no-cache'` khi tải gói. Chưa sửa thì dặn người dùng thử bằng tab ẩn danh.
2. **Chữ trên web khác bản Windows.** Theme dùng `SystemFont` (Cambria → Times New Roman → Georgia) ở
   `ui/theme/menu_theme.tres`, `ui/area_title/area_title.tscn`, `ability_acquire_panel.tscn`. Web không đọc được font
   của máy nên rơi về font mặc định của Godot. Hết lỗi khi game kèm file font riêng (người dùng đang chọn font).
3. Dung lượng: engine chiếm ~109 MB (Windows), ~40 MB (web `index.wasm`); bản Mac gấp đôi engine vì chứa cả Intel và
   Apple Silicon. Phần nội dung game ~186 MB (model/scene ~74, texture ~63, nhạc ~40).
