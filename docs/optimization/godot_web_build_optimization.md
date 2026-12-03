# Tối ưu bản build Godot (Windows + Web/itch.io) — ghi chép áp dụng lại cho game khác

Dự án: Foxy (Godot 4.7.2, GDScript, renderer **Compatibility**). Ngày làm: 2026-12-02, nhánh `perf/web-and-cleanup`.
Ràng buộc: **không được làm giảm độ đẹp của đồ hoạ / hiệu ứng**. Mọi kết luận dưới đây đều có số đo; chỗ nào chưa chứng minh
được thì ghi rõ "chưa chứng minh".

---

## 0. Kết quả tóm tắt

| Hạng mục | Trước | Sau |
|---|---|---|
| File resource trong project | 3.761 | 3.250 (xoá 511 file rác, ~109 MB khỏi bản Windows/Mac) |
| Dữ liệu người chơi web phải tải (pck) | 234,6 MB | **140,9 MB (−40%)** |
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
  45 giây chưa nhận byte nào, rồi bị ngắt). File `.br` thì gửi kèm `Content-Encoding: br`.
- Chọn **Kind of project = HTML**; chỉ file web được tick "played in the browser". Nếu tick nhầm file Windows, itch báo
  "Zip contains file that is too large" cho file `.pck` của bản Windows.
- Ô **"Disable new downloads & purchases"** trong Visibility làm trang báo "This game is currently unavailable".

### Chia dữ liệu thành 2 gói (vì `index.pck` > 200 MB)
- Preset **Web**: `exclude_filter` bỏ các thư mục nặng (ở Foxy: texture đền và tường đá gió).
- Preset **Web Extra Pack**: `export_filter="resources"`, chỉ chứa các thư mục đó. Xuất bằng **Export PCK/ZIP**
  (bấm nhầm Export Project sẽ sinh thêm `extra.html`, `extra.wasm`... thừa).
- Autoload `WebPackLoader` (`autoload/web_pack_loader/`) gọi `ProjectSettings.load_resource_pack(path, false)` trong
  `_init()` (sớm nhất có thể), chỉ khi `OS.has_feature("web")`. `replace_files = false` để gói phụ không ghi đè file hệ thống
  của gói chính (uid cache, class cache).
- Cảnh báo "invalid UID … using text path instead" cho file trong gói phụ là bình thường (gói chính chỉ ghi UID của file nó
  chứa); Godot vẫn nạp đúng theo đường dẫn.

### Trang khởi động riêng (`autoload/web_pack_loader/web_shell.html`, preset Web → Custom HTML Shell)
Bản sao trang mẫu chính thức Godot 4.7.2 (`misc/dist/html/full-size.html`), chỉ đổi phần tải:
- **Tải song song** engine (`engine.init`) và cả 2 gói (tự `fetch`), rồi `engine.preloadFile(buffer, ten)` và
  `engine.start({args: ['--main-pack', 'index.pck']})`.
- **Tự đếm tiến trình**: Godot chỉ hiện thanh tiến trình khi biết dung lượng *mọi* file; gói phụ không có trong
  `GODOT_CONFIG.fileSizes` nên cả thanh bị tắt. Script đóng gói ghi dung lượng gốc vào `FOXY_PACK_SIZES`.
- **Ưu tiên `.br`, tự quay về `.pck`**: kiểm 4 byte đầu là chữ ký `GDPC`; sai (máy chủ không giải nén) hoặc 404 → tải bản
  thường. Thử lại 3 lần mỗi file.
- Không sửa được bằng ô Head Include: script trong `<head>` chạy trước `index.js`, còn `Engine` của Godot 4.7 tạo prototype
  riêng cho từng instance nên không vá từ ngoài được.
- Bản web release **khoá việc mở scene từ dòng lệnh** (`disable_path_overrides`).

### Script đóng gói `dev/tools/package_web_itch.py`
```
python dev/tools/package_web_itch.py D:/FoxyWeb D:/FoxyWeb_itch.zip
```
Nén Brotli (lệnh `brotli` có sẵn trong Git for Windows), ghi `FOXY_PACK_SIZES`, bỏ file thừa, kiểm giới hạn itch,
không ghi đè zip có sẵn. Kết quả Foxy: `index.pck` 109,5 → 70,8 MB; `extra.pck` 89,2 → 70,1 MB.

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
5. [ ] Gói nào > 200 MB: chia gói, nạp gói phụ trong `_init()` của autoload, `replace_files = false`.
6. [ ] Custom HTML shell: tải song song, tự đếm tiến trình, ưu tiên `.br` có kiểm chữ ký `GDPC` và quay về bản thường.
7. [ ] Nén Brotli sẵn trước khi up; kiểm giới hạn itch bằng script trước khi tạo zip.
8. [ ] Bỏ `print` dò lỗi trong code chạy thường xuyên (trên web mỗi `print` là một lần ghi console).
9. [ ] Đo hiệu năng: tách thời gian script và thời gian khung, lặp ≥ 5 lần xen kẽ, không đo FPS trong trình duyệt vẽ bằng CPU.
10. [ ] Chạy thử bản web thật (server tạm gửi `.br` có `Content-Encoding: br`, và một lần không có `.br` để thử đường dự phòng).
