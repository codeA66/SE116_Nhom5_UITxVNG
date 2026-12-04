# Tối ưu bản build Godot (Windows + Web/itch.io) — ghi chép áp dụng lại cho game khác

Dự án: Foxy (Godot 4.7.2, GDScript, renderer **Compatibility**). Ngày làm: 2026-12-02, nhánh `perf/web-and-cleanup`.
Ràng buộc: **không được làm giảm độ đẹp của đồ hoạ / hiệu ứng**. Mọi kết luận dưới đây đều có số đo; chỗ nào chưa chứng minh
được thì ghi rõ "chưa chứng minh".

---

## 0. Kết quả tóm tắt

| Hạng mục | Trước | Sau |
|---|---|---|
| File resource trong project | 3.761 | 3.250 (xoá 511 file rác, ~109 MB khỏi bản Windows/Mac) |
| Dữ liệu người chơi web phải tải (pck) | 234,6 MB | **158,7 MB (−32%)** trên itch: gửi `.pck` thường, CDN itch tự nén gzip (đo 03/12) |
| Phải tải trước khi thấy menu (bản web) | 198,6 MB pck + engine | **34,6 MB pck + engine** (03/12: chia gói theo khu, gói khu tải ngầm sau) |
| Texture đền (Hub), 22 ảnh | 2048², 81 MB | 1024², ~20 MB (so ảnh trước/sau: lệch trung bình < 1/255) |
| Thanh tiến trình bản web | đứng yên (không biết tổng) | chạy thật, có chữ "x / y MB" |
| Hai gói pck bản web | tải lần lượt | tải song song cùng engine |
| Tia laser trên web | phần lớn tia biến mất | hiện đủ, hình giữ nguyên |
| Đạn linh hồn Ashwing trên web | cùng lỗi với laser | đã sửa cùng cách (chưa chạy thử trên web) |
| Lệnh `print` dò lỗi còn sót | in hàng chục dòng mỗi lần vào game | bỏ |

Test CI (`dev/ci/ci_suite.txt`) chạy lại sau khi xoá file: 19/19 đạt.

---

## 1. Quét và xoá file rác (không bao giờ dùng tới nhưng vẫn vào bản build)

### Vì sao cần
Preset export mặc định là "Export all resources": mọi file Godot nhận là resource đều bị đóng gói, kể cả ảnh concept,
ảnh preview, model thử, gói asset bên thứ ba còn nguyên bộ. Ở Foxy: **104 ảnh concept/preview (79 MB)**, phần không dùng của
gói KayKit (16 MB), 200 model không scene nào dùng (8 MB)...

### Cách quét đúng (đã thử, đây là cách cho kết quả chính xác)
1. **Lấy đồ thị phụ thuộc từ chính Godot**, không tự viết bộ đọc file: chạy Godot không giao diện với một script `extends SceneTree`
   (đặt ngoài project), duyệt mọi file, gọi `ResourceLoader.get_dependencies(path)`.
   - File `.scn` / `.res` nhị phân **có nén** (RSCC): tự đọc bằng Python không ra gì → phải để Godot mở
     (`ResourceLoader.load(path, "", CACHE_MODE_IGNORE)`), rồi đọc chuỗi `res://` / `uid://` trong thuộc tính
     (`PackedScene.get_state().get_node_property_value`). Ví dụ: đường dẫn khu đích của cổng nằm trong phòng nhị phân.
2. **Bổ sung những liên kết Godot không coi là "phụ thuộc"**:
   - chuỗi `res://` / `uid://` viết trong script, `.tres`, `.tscn`, `project.godot`, `export_presets.cfg`;
   - `preload("duong/dan/tuong/doi.gd")` và `#include "..."` tương đối;
   - **`class_name`**: script A dùng kiểu `B` thì xoá B là lỗi biên dịch dù không có "phụ thuộc";
   - **glTF trỏ tới `.bin` và ảnh** bằng đường dẫn tương đối trong JSON (`images[].uri`, `buffers[].uri`) — đây là dữ liệu
     nguồn để import lại, xoá là hỏng model;
   - **thư mục được quét lúc chạy** (`DirAccess`, `ResourceLoader.list_directory`): mọi file trong đó tính là đang dùng;
   - file Godot tự dùng mà không ai trỏ tới: `default_bus_layout.tres`, icon project.
3. **Gốc = game**: `project.godot` (scene khởi động, autoload). Không tính `tests/`, `dev/`, `output/` là gốc.
   - Chỉ test/công cụ dùng → giữ trong repo, **loại khỏi bản build** bằng `exclude_filter`.
   - Scene đứng một mình (preview, demo, kit module) → giữ trong repo, loại khỏi bản build.
   - Không ai dùng → ứng viên xoá.
4. **Kiểm tra lần hai bằng cách khác**: lấy đường dẫn (thư mục + tên, không chỉ tên — trùng tên rất nhiều) của từng ứng viên,
   tìm trong toàn bộ văn bản project. Mọi chỗ còn trỏ tới phải xem tay.
5. **Kiểm tra chéo** với thứ biết chắc đang dùng (mọi khu chính, texture hub, player, autoload...).

### Bẫy đã gặp (bắt được trước khi xoá)
- File `.bin` của model glTF bị báo "không dùng" → thêm bước đọc JSON của glTF.
- Danh sách lẫn `CLAUDE.md`, `AGENTS.md`, `README.md` (không phải resource, không vào build) → **chỉ xét file
  `ResourceLoader.exists()` trả true**; file luật không bao giờ được nằm trong danh sách xoá.
- Dò theo tên file bị trùng: `barbarian_texture.png` có ở 7 thư mục → dò theo đường dẫn.
- 3 shader `vfx_library` bị nghi đang dùng vì đường dẫn đuôi giống bộ `fire_toad_vfx` → xem tay mới biết là bộ khác.

### Sau khi xoá phải chạy
- `git rm` (khôi phục được từ lịch sử), xoá kèm `.import` và `.uid`.
- `godot --headless --import` → không được có lỗi thiếu file.
- Quét phụ thuộc lần nữa → 0 tham chiếu tới file đã xoá.
- Toàn bộ test CI.
- Cập nhật `export_files` của preset nào liệt kê file đích danh (preset "Web Extra Pack").

Danh sách đã xoá: `docs/optimization/unused_resources_2026-12-02.md`.

---

## 2. Bản web cho itch.io

### Giới hạn của itch (trang https://itch.io/docs/creators/html5)
- Mỗi file sau giải nén ≤ **200 MB**, tổng ≤ **500 MB**, ≤ 1.000 file, `index.html` ở gốc zip.
- CDN của itch **tự gzip** `.pck`, `.wasm`... lúc gửi. File lớn → lần đầu có người tải phải chờ máy chủ nén (đo được:
  45 giây chưa nhận byte nào, rồi bị ngắt).
- **SAI đã sửa (03/12/2026):** bản 02/12 ghi "itch gửi `.br` kèm `Content-Encoding: br`" mà chưa kiểm chứng. Đọc header thật
  trên `html-classic.itch.zone` (bản v4): file `.br` đã bị itch **giải nén lúc upload**, gửi nguyên bản gốc, không nén
  (`index.pck.br` dài 109.451.544 byte, mở đầu `GDPC`). Còn `.pck` thường thì CDN gửi kèm `Content-Encoding: gzip`
  (index 86,0 MB, extra 72,7 MB). Nên bản v4 bắt người chơi tải 199 MB không nén thay vì 158,7 MB.
  Cách đúng cho itch: **không nén sẵn**, để CDN tự nén. Host khác không tự nén thì nén sẵn `.gz` (`--gz`) và tự giải nén
  trong trang bằng `DecompressionStream('gzip')`, không dựa vào header của máy chủ.
- Chọn **Kind of project = HTML**; chỉ file web được tick "played in the browser". Nếu tick nhầm file Windows, itch báo
  "Zip contains file that is too large" cho file `.pck` của bản Windows.
- Ô **"Disable new downloads & purchases"** trong Visibility làm trang báo "This game is currently unavailable".

### Chia dữ liệu theo khu (03/12/2026): trước menu chỉ tải gói chung
Người chơi web bỏ đi nếu phải chờ lâu trước khi thấy game (Poki: ~10 MB đã mất ~20% người chơi; CrazyGames yêu cầu tải
ban đầu ≤ 50 MB). Bản cũ bắt tải ~160 MB nén trước menu, nên chia:
- **`core.pck`** (gói chung, ~35 MB): engine data, mọi script, menu, player, UI, dữ liệu `.tres` dùng chung. Tải trước menu.
- **`zone_<khu>.pck`**: tài nguyên chỉ một khu dùng (Hub 27,9 MB, Gió 55,2 MB, Lửa 20,1 MB). Vào menu là tải ngầm lần lượt
  theo `prefetch_order` (Hub → Gió → Lửa); người chơi vào khu chưa tải xong thì màn chờ hiện "x / y MB".
- Gói đã tải được giữ trong **Cache API** của trình duyệt (tên bộ đệm có mã phiên bản = băm nội dung gói), mở lại game không
  tải lại; bản mới tự xoá bộ đệm cũ.

**Quy trình xuất (Godot phải đóng):**
1. Xoá `.godot/exported`, xuất preset **Web** (`--export-release "Web" D:/FoxyWeb/index.html`) và **Web Extra Pack**
   (`--export-pack "Web Extra Pack" D:/FoxyWeb/extra.pck`) như cũ.
2. Chia gói: `Godot --headless --path . -s res://dev/tools/web_packs/split_web_packs.gd -- D:/FoxyWeb`
   (ghi `core.pck`, `zone_*.pck`, `web_packs.json`).
3. Kiểm tra bản đã chia, chạy y như người chơi mới vào (chỉ có `core.pck`, vào menu, rồi nạp từng gói, vào khu, nạp mọi tài
   nguyên trong gói; bắt lỗi thiếu file theo từng giai đoạn bằng `Logger`):
   `Godot --main-pack D:/FoxyWeb/core.pck -s <đường dẫn tuyệt đối>/dev/tools/web_packs/verify_web_packs.gd -- D:/FoxyWeb`
   (đặt `APPDATA` sang thư mục tạm). Phải ra `RESULT fails=0` mới được đóng gói.
4. Đóng gói: `python dev/tools/package_web_itch.py D:/FoxyWeb D:/FoxyWeb_itch_vN.zip` (dừng nếu gói cũ hơn `index.pck`).

**Luật chia** (`dev/tools/web_packs/web_pack_splitter.gd`, cấu hình `web_pack_layout.tres`):
- Gói chung = bao đóng phụ thuộc (`ResourceLoader.get_dependencies`) của scene chính, autoload, `core_roots`, **mọi script**
  và mọi tài nguyên script trỏ tới bằng **đường dẫn chữ** (`"res://…"`, `"uid://…"`, thư mục quét bằng `list_directory`,
  phần đầu của đường dẫn ghép `…/%s.png`).
- Phần còn lại trong bao đóng của scene thuộc thư mục một khu → gói khu đó; ≥ 2 khu dùng → gói chung.
- Script luôn ở gói chung: `class_name` và `preload` phải có trước khi khu nào được tải (chưa ai kiểm chứng việc tìm
  `class_name` / UID trong gói phụ trên Godot 4.7).
- Thêm khu mới: thêm dòng vào `zone_folders` và `prefetch_order` của `web_pack_layout.tres`. Test báo lỗi nếu quên.

**Lỗi đã gặp khi làm (test đã bắt lại):**
- Boot nạp menu chính bằng đường dẫn chữ, nên lúc đầu chỉ tính "đường dẫn chữ trỏ vào file của khu" là thiếu: cả cây phụ
  thuộc của menu (zone_registry, `hub.tres`, catalog charm, tutorial) bị chia vào gói Hub → menu báo "Cannot open file".
  Đúng: mọi đường dẫn chữ đều là gốc của gói chung.
- Script dựng map trong `docs/` (thư mục `.gdignore`, Godot không xuất) trỏ tới thư mục `fire_kit` → 10 MB model Lửa bị kéo
  vào gói chung. Đúng: bỏ qua thư mục có `.gdignore`.
- Thư mục chứa thư mục khu (vd. `"res://levels/"` của bảng dịch chuyển) không được tính, không thì cả game dồn vào gói chung.

**Test:** `tests/project/web_packs/test_web_packs.tscn` (trong `dev/ci/ci_suite.txt`): file của menu thuộc gói chung, khu
không cần file của khu khác, gói chung không cần file của khu, script không vào gói khu, mọi khu trong zone_registry có trong
layout, ghi/đọc pck đúng định dạng, luật đường dẫn chữ, `WebPackLoader` không chặn đổi khu ngoài web.

**Trong game:** autoload `WebPackLoader` đọc `window.foxyPacks` do trang tạo; `SceneManager.change_zone` gọi
`WebPackLoader.ensure_for(zone_path)` sau khi tối màn (khu chưa tải xong thì chờ, hiện `DownloadOverlay`). Gói tải xong được
trang chép vào hệ thống file ảo (`engine.copyToFS('/foxy_packs/…')`) rồi game gọi `load_resource_pack(path, false)`.
Editor / bản Windows: không có `window.foxyPacks` nên không làm gì.

### Hai preset xuất (vì một gói > 200 MB không xuất được lên itch)
- Preset **Web**: `exclude_filter` bỏ các thư mục nặng (texture đền, tường đá gió). Preset **Web Extra Pack**:
  `export_filter="resources"`, chỉ chứa các thư mục đó. Xuất bằng **Export PCK/ZIP** (bấm nhầm Export Project sẽ sinh thêm
  `extra.html`, `extra.wasm`... thừa). Tool chia gói gộp cả hai rồi chia lại theo khu.
- Cảnh báo "invalid UID … using text path instead" cho file của Web Extra Pack là bình thường (uid cache của preset Web
  không có các file đó); Godot vẫn nạp đúng theo đường dẫn.

### Trang khởi động riêng (`autoload/web_pack_loader/web_shell.html`, preset Web → Custom HTML Shell)
Bản sao trang mẫu chính thức Godot 4.7.2 (`misc/dist/html/full-size.html`), chỉ đổi phần tải:
- **Tải song song** engine (`engine.init`) và gói chung (tự `fetch`), rồi `engine.preloadFile(buffer, ten)` và
  `engine.start({args: ['--main-pack', 'core.pck']})`. Gói khu tải theo yêu cầu của game qua `window.foxyPacks.request(id)`.
- **Tự đếm tiến trình**: Godot chỉ hiện thanh tiến trình khi biết dung lượng *mọi* file. Script đóng gói ghi dung lượng gốc
  vào `FOXY_PACK_SIZES`, cách chia gói vào `FOXY_PACKS`, mã phiên bản vào `FOXY_PACKS_VERSION`.
- **`.pck.gz` tự giải nén**: chỉ thử khi bản đóng gói có kèm `.gz` (bản itch không kèm, khỏi tốn một lần 404). Đọc 4 byte đầu:
  `1f 8b` → `DecompressionStream('gzip')`; `GDPC` → dùng luôn. Lỗi mạng thì thử lại 3 lần. Biết trước dung lượng gốc nên cấp
  phát buffer một lần.
- Không sửa được bằng ô Head Include: script trong `<head>` chạy trước `index.js`, còn `Engine` của Godot 4.7 tạo prototype
  riêng cho từng instance nên không vá từ ngoài được.
- Bản web release **khoá việc mở scene từ dòng lệnh** (`disable_path_overrides`).

### Script đóng gói `dev/tools/package_web_itch.py`
```
python dev/tools/package_web_itch.py D:/FoxyWeb D:/FoxyWeb_itch.zip
```
Cần `web_packs.json` (chạy tool chia gói trước). Mặc định cho itch: không nén sẵn (CDN tự nén). `--gz`: nén gzip mức 9 cho
host khác. Ghi `FOXY_PACK_SIZES` / `FOXY_PACKS` / `FOXY_PACKS_VERSION`, chỉ lấy `index.*` (trừ `index.pck` gốc) và các gói đã
chia, kiểm giới hạn itch, không ghi đè zip có sẵn.

---

## 3. Lỗi chỉ có trên web: `instance uniform` (per-instance shader uniform)

### Triệu chứng
Tia laser: logic chạy đúng (đổi pha, `Beam.visible = true`, độ dài/bề rộng giống hệt bản máy tính) nhưng trên web phần lớn
tia không được vẽ, mỗi lúc chỉ còn khoảng 1 tia. Bản máy tính (OpenGL 3.3) và ANGLE (OpenGL ES 3.0) đều vẽ đủ.

### Cách xác định (thí nghiệm, không đoán)
1. Loại dữ liệu/vật lý: in `ray_length`, `ray_width`, `envelope`, kết quả RayCast trên web → giống hệt máy tính.
2. Loại "dùng chung material": mỗi tia một bản sao material nhưng vẫn `instance uniform` → vẫn mất.
3. Đổi `instance uniform` → `uniform` thường, mỗi tia một material, chép tham số mỗi khung → **trên web hiện đủ tia**.
   Ghi chú trong code dự án cũng xác nhận renderer Compatibility chỉ có số ô instance uniform giới hạn cho cả màn.

### Cách sửa (hình giữ nguyên)
- Shader: `instance uniform` → `uniform`, công thức giữ nguyên.
- Script: mỗi mesh một `material_override = mat.duplicate()` (một lần lúc tạo), `set_shader_parameter` thay cho
  `set_instance_shader_parameter`. Không thêm draw call (mỗi mesh vốn là một lệnh vẽ riêng).
- Đã áp dụng: `beam.gdshader`, `flare.gdshader`, `laser_vfx.gd`, `ashwing_p2_spirit_v2.gdshader`,
  `ashwing_p2_spirit_projectiles.gd`.

### Quy tắc cho game sau
**Nhắm web/Compatibility thì không dùng `instance uniform`.** Cần tham số riêng từng vật thể: material riêng + uniform
thường, hoặc truyền qua `COLOR` / `INSTANCE_CUSTOM` của MultiMesh / particle.

---

## 4. Đo hiệu năng — cách làm và bẫy

### Công cụ đo tạm
Autoload tạm (gắn qua `override.cfg`, không commit) in mỗi giây: FPS, khung tệ nhất, số khung > 33 ms,
`RENDER_TOTAL_DRAW_CALLS_IN_FRAME`, objects, primitives, node, vật lý. Muốn đóng `override.cfg` vào bản web thử: thêm vào
`include_filter` của preset rồi **trả preset về ngay** (sao lưu trong thư mục tạm riêng của phiên, không dùng Temp chung
của Windows — một lần bị tiến trình khác dọn mất bản sao lưu).

### Bẫy đã gặp
- `Performance.TIME_PROCESS` là **thời gian cả khung hình**, không phải thời gian script. Muốn biết script nặng không:
  tắt `set_process(false)` từng nhóm script trong 1 giây rồi đo — ở Foxy, cả 7 script chạy mỗi khung ở hub đều < 1 ms.
- Trình duyệt nhúng trong app vẽ bằng CPU (1–3 FPS, GPU báo "WebKit WebGL") → **không dùng số FPS ở đó**; số lệnh vẽ,
  object, primitive thì vẫn đúng.
- Laptop (GeForce MX230) **nhảy giữa 2 mức** ~16 ms và ~45–65 ms, giữ nhiều giây, bất kể bật tắt gì → mỗi thí nghiệm phải
  lặp **5 lần xen kẽ nền/thử**, lấy trung vị; một lần đo đơn lẻ cho kết luận sai (từng thấy "tắt đèn giảm 38 ms" nhưng
  không lặp lại được).

### Kết quả đo (máy tính, 1280×720, renderer Compatibility, trung vị 5 lần)
- Số lệnh vẽ 70–350, script vài ms → **không phải** nút thắt.
- Vẽ nửa độ phân giải: −4 đến −20 ms → game **nghẽn ở số điểm ảnh** (fill rate).
- Tắt bóng đổ: −5 ms (map Gió), −11 ms (tier 2 Lửa). Đèn omni/spot, glow, sương mù, particle, mesh shader riêng: không
  giảm ổn định.
- Cơn giật chính là lúc khung nhảy lên 45–65 ms nhiều giây — giống GPU laptop hạ xung (nhiệt / tiết kiệm điện) hơn là do
  game; **chưa chứng minh** (không đọc được xung/nhiệt GPU).

### Đã cân nhắc nhưng không làm (theo yêu cầu "đồ hoạ phải đẹp")
- Giảm độ phân giải 3D, giảm chất lượng bóng đổ, mục "Chất lượng đồ hoạ" trong Cài đặt: hiệu quả nhất theo số đo nhưng làm
  giảm độ nét/bóng → người dùng không chọn.

### Việc còn mở
- Đo trên Chrome thật (GPU thật) của người chơi để biết bản web chậm ở đâu (web còn chậm thêm vì WebAssembly một luồng).

---

## 5. Checklist áp dụng cho game khác

1. [ ] Bản web: renderer Compatibility, **tắt Thread Support** (khỏi cần SharedArrayBuffer trên itch).
2. [ ] Không dùng `instance uniform` trong shader nếu có bản web.
3. [ ] Preset export: `exclude_filter` bỏ `tests/*`, `output/*`, công cụ dev, ảnh concept/preview.
4. [ ] Quét file rác bằng đồ thị phụ thuộc của Godot (mục 1), kiểm hai lớp, rồi `git rm` + import + test.
5. [ ] Chia gói theo khu: trước menu chỉ tải gói chung (script, menu, dữ liệu dùng chung), gói khu tải ngầm và chờ khi vào khu
   chưa tải xong. Đường dẫn chữ trong script là gốc của gói chung. Kiểm bản xuất bằng cách chạy chỉ với gói chung rồi nạp
   từng gói, bắt lỗi thiếu file theo giai đoạn. Mỗi gói ≤ 200 MB, `replace_files = false`.
6. [ ] Custom HTML shell: tải song song, tự đếm tiến trình, ưu tiên `.gz` tự giải nén bằng `DecompressionStream`, kiểm chữ ký
   `GDPC` và chỉ quay về bản thường khi thiếu `.gz`. Không dựa vào `Content-Encoding` của máy chủ.
7. [ ] Đọc header thật của host (curl `-r 0-15`, xem `Content-Encoding`, `Content-Range`) rồi mới chọn nén sẵn hay để host nén;
   kiểm giới hạn itch bằng script trước khi tạo zip.
8. [ ] Bỏ `print` dò lỗi trong code chạy thường xuyên (trên web mỗi `print` là một lần ghi console).
9. [ ] Đo hiệu năng: tách thời gian script và thời gian khung, lặp ≥ 5 lần xen kẽ, không đo FPS trong trình duyệt vẽ bằng CPU.
10. [ ] Chạy thử bản web thật với server tạm **không** gửi `Content-Encoding` (giống itch), một lần có gửi, và một lần thiếu
    `.gz` để thử đường dự phòng. Xem tab mạng: mỗi gói chỉ được tải đúng một lần.
