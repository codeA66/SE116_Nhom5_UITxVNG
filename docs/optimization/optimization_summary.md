# Foxy: tổng hợp các tối ưu đã làm (cập nhật 11/12/2026)

File tổng hợp, đọc trước các file chi tiết trong `docs/optimization/`. Nội dung gồm:
- các tối ưu đã làm cho game;
- số đo thật;
- bản vá engine Godot cho bản web;
- việc còn treo.

Chi tiết kỹ thuật:
- `docs/optimization/godot_web_build_optimization.md`: bản web, dịch shader, template vá engine.
- `docs/optimization/wind_load_lag_2026-12-04.md`: tải map Gió, lag lúc chơi, tách tier.
- `docs/optimization/unused_resources_2026-12-02.md`: xoá file rác.

Ký hiệu trạng thái:
- **[main]**: đã merge vào main. Đã kiểm lại trên `origin/main` ngày 09/12.
- **[chưa commit]**: đã làm và đo, chưa commit / merge.
- **[đề xuất]**: chưa làm.

---

## 1. Kết quả chính

| Hạng mục | Trước | Sau | Trạng thái |
|---|---|---|---|
| **Web: vào Hub chơi được** (Chrome, Intel UHD, cache trống) | 119 s (148–155 s trước khi sửa warmup) | **30 s** | [main, PR #157, 09/12] |
| **Web: vào Gió tier 1 chơi được** | 138 s | **50 s** | [main, PR #157] |
| **Web: vào Hub chơi được, vá engine lần 2** (dịch shader song song, đo cùng ngày 11/12) | 22–25 s (TB 24 s) | **17 s** (−29%) | [chưa commit, 11/12, mục 2.6] |
| **Web: vào Gió tier 1 chơi được, vá engine lần 2** | 40–44 s (TB 42 s) | **24–25 s** (−42%) | [chưa commit, 11/12, mục 2.6] |
| Web: thời gian đứng hình trong lúc warmup, vá lần 2 (Hub / Gió) | 15–17 s / 29–33 s | 11–12 s / 13–15 s | [chưa commit, 11/12] |
| Web: khung đứng lâu nhất lúc tải | 12,7–18,5 s | **3,8–3,9 s** | [main, PR #157] |
| Web: shader còn phải dịch sau khi thanh tải đầy (Hub) | 30 chương trình, 15,6–24,4 s | 6 chương trình, 0,7 s | [main, PR #157] |
| File resource trong project | 3.761 | 3.250 (xoá 511 file rác, ~109 MB khỏi bản Windows/Mac) | [main] |
| Dữ liệu web phải tải trước menu | ~170–199 MB | **~35 MB** (gói chung core.pck; bản 09/12: 46,7 MB) | [main, PR #141] |
| Tổng dữ liệu web (gzip qua CDN itch) | 234,6 MB | ~121 MB | [main, PR #141] |
| Mở game web lần 2 | tải lại toàn bộ | lấy từ bộ nhớ đệm trình duyệt (menu sau ~9,5 s) | [main, PR #141] |
| Texture đền (Hub), 22 ảnh | 2048², 81 MB | 1024², ~20 MB, lệch màu trung bình < 1/255 | [main, PR #141] |
| Lỗi "Invalid UID" khi vào Hub (web) | 148 dòng lỗi đỏ | 0 | [main, PR #141] |
| Frame dài nhất lúc vào map Gió (web) | 46,5 s | 12,5 s | [main, Tom] |
| Frame dài nhất lúc vào map Lửa (web) | 67,4 s | 6,0 s | [main, Tom] |
| Hồi sinh / nạp lại map Gió (PC) | 4,7–12,4 s | **2,8–3,0 s** | [main, 05/12] |
| Vào map Gió: frame đứng dài nhất (PC) | 3,2–4,3 s | 1,6–1,7 s | [main, 05/12] |
| Vào map Gió (tách 3 tier) | 6,5–7,0 s | **3,9–4,3 s** | [main, 05/12] |

---

## 2. Vá engine Godot cho bản web (template tự build): thay đổi lớn nhất

Đây là phần duy nhất **sửa mã nguồn C++ của Godot**. Mọi tối ưu khác đều nằm trong code GDScript và cấu hình của project.

### 2.1 Vấn đề tìm ra
- Bản web chạy renderer Compatibility (WebGL2, một luồng). Godot **dịch shader đồng bộ**:
  - gọi `linkProgram` rồi hỏi ngay `LINK_STATUS`, nên luồng chính đứng chờ Chrome dịch;
  - Chrome dịch qua ANGLE → Direct3D 11, mỗi chương trình mất 50–2000 ms trên Intel UHD;
  - Godot 4.7.2 không dùng extension `KHR_parallel_shader_compile`, nên cả màn tải cũng đứng hình theo.
- Đo thật: tải scene chỉ mất 1–5 s, còn **khoảng 95% thời gian tải là dịch shader**.
- Đọc mã Godot 4.7.2 (`drivers/gles3/shader_gles3.cpp`, hàm `ShaderGLES3::_initialize_version`, gọi từ
  `_version_bind_shader`) thì thấy: lần đầu dùng một shader, Godot **dịch sẵn 4 biến thể mặc định** (color,
  color_instancing, depth, depth_instancing) với bộ cờ mặc định.
- Cảnh thật luôn vẽ bằng bộ cờ khác (có `DISABLE_LIGHTMAP`...), nên **các biến thể mặc định này không bao giờ được vẽ**.
  Đã đếm lệnh vẽ theo từng chương trình: 0 lệnh vẽ. Particle còn dịch thêm một bản 2D vô dụng.
- Thời gian dịch phí vào các biến thể vô dụng:
  - Hub: 184 chương trình, 80 s trên tổng 119 s.
  - Gió tier 1: 200 chương trình, 81 s trên tổng 138 s.

### 2.2 Bản vá
File `drivers/gles3/shader_gles3.cpp`, hàm `_initialize_version`: bọc 3 dòng dịch biến thể mặc định trong
`#ifndef WEB_ENABLED`.

```cpp
for (int i = 0; i < variant_count; i++) {
    p_version->variants.push_back(AHashMap<uint64_t, Version::Specialization>());
#ifndef WEB_ENABLED
    Version::Specialization spec;
    _compile_specialization(spec, i, p_version, specialization_default_mask);
    p_version->variants[i].insert(specialization_default_mask, spec);
#endif
    // Foxy (SE116): web bỏ dịch sẵn biến thể mặc định; _version_bind_shader dịch đúng biến thể ở lần vẽ đầu
}
```

- Chỉ bản web đổi; bản Windows / Mac dùng template chính thức, giữ nguyên.
- Biến thể nào được vẽ thật thì `_version_bind_shader` vẫn dịch ở lần dùng đầu. Đường dịch khi cần có sẵn trong engine,
  bản vá không thêm logic mới.
- Cache shader của Godot vốn tắt trên web, nên không bị ảnh hưởng.

### 2.3 Kết quả đo (Chrome headless, GPU Intel UHD thật, cache trống)

| Khu | Template | Tới lúc chơi được | Dịch biến thể mặc định | Khung đứng lâu nhất lúc tải |
|---|---|---|---|---|
| Hub | chính thức | 119 s | 184 chương trình / 80 s | 18,5 s |
| Hub | **vá** | **30 s** | 0 | **3,8 s** |
| Gió tier 1 | chính thức | 138 s | 200 chương trình / 81 s | 12,7 s |
| Gió tier 1 | **vá** | **50 s** | 0 | **3,9 s** |

- Số giây dịch biến thể thật gần như không đổi (Hub 9,6 → 10,4 s, Gió 19,2 → 22,9 s). Phần giảm thời gian tải là nhờ bỏ
  biến thể mặc định.
- Console không có lỗi hay cảnh báo nào, kể cả "shader failed to compile".
- Ảnh chụp sau khi chơi thử: vật liệu, đèn, bóng, nước, vệt gió hiện đúng. Về lý thuyết hình giống hệt, vì mọi lệnh vẽ
  vẫn dùng đúng chương trình như trước.

### 2.4 Nơi để file và cách dùng
- Thư mục `D:\GodotData\web_template_foxy\` gồm:
  - `web_nothreads_release.zip`: template đã build (khoảng 10 MB). Từ 11/12 là bản có cả hai bản vá (mục 2.2 và 2.6);
  - `web_nothreads_release_2026-12-09_old.zip`: template 09/12, chỉ có bản vá mục 2.2. Muốn quay lại thì đổi tên file
    này thành `web_nothreads_release.zip`;
  - `foxy_web_shader.patch`: bản vá đầy đủ (mục 2.2 + 2.6);
  - `skip_default_variants.patch`: bản vá cũ, chỉ có mục 2.2;
  - `build_web.sh`: lệnh build.
- Preset **Web** và **Web Extra Pack** trỏ `custom_template/release` vào file zip này.
- Máy khác muốn xuất bản web có hai cách:
  - chép thư mục trên về đúng đường dẫn;
  - hoặc xoá dòng `custom_template/release` để dùng template chính thức. Khi đó vẫn chạy được, nhưng tải chậm lại như cũ.

### 2.5 Build lại (bắt buộc mỗi lần nâng phiên bản Godot)
1. Lấy mã nguồn đúng tag: `git clone --depth 1 --branch <bản>-stable https://github.com/godotengine/godot`.
2. Cài Emscripten bằng emsdk (`emsdk install <bản>`, rồi `emsdk activate`), sau đó `pip install scons`.
3. Áp bản vá: `git apply foxy_web_shader.patch`. Không áp thêm `skip_default_variants.patch`, vì nó đã nằm trong
   file này.
4. Build: `scons platform=web target=template_release threads=no production=yes`.
5. Đổi tên file kết quả thành `web_nothreads_release.zip`, chép vào thư mục template.

Ghi chú:
- Bản 09/12 build bằng Emscripten 4.0.20 và chạy tốt.
- CI của Godot 4.7.2 ghi `EM_VERSION: 4.0.11`. Bản Emscripten dùng cho template chính thức thì chưa kiểm tra.
- Máy nhóm trưởng build mất 42–43 phút. Build lại sau khi sửa vài file `drivers/gles3` mất 13–14 phút, vì giữ file
  trung gian.
- Cần khoảng 3 GB trống tạm thời: mã nguồn 0,4 GB, emsdk ~2 GB, file trung gian 0,5 GB.
- Build xong chỉ cần giữ file zip. Bản 11/12 build ở `D:\GodotBuild`; thư mục này xoá được.
- `threads=no`: dùng bản không đa luồng vì itch không bật được header cross-origin isolation. Bản web đa luồng đã thử
  trước đây, chạy lag hơn và tải lâu hơn, nên bỏ.

### 2.6 Bản vá thứ hai: dịch shader song song (11/12/2026) [chưa commit]

**Vấn đề còn lại sau bản vá 09/12**
- Bản web vẫn dịch từng shader một, và trang đứng hình trong lúc chờ:
  - Godot gọi `linkProgram` rồi hỏi ngay `LINK_STATUS`, nên luồng chính phải chờ Chrome dịch xong;
  - shader vật liệu 3D mất 7,7–9,0 s ở Hub và 18,3–19,9 s ở Gió tier 1, cộng dồn từng cái.
- Chrome có extension WebGL `KHR_parallel_shader_compile`:
  - trình duyệt dịch nhiều chương trình cùng lúc trên luồng nền;
  - game hỏi `COMPLETION_STATUS_KHR` để biết xong chưa mà không phải chờ.
- Godot 4.7.2 không dùng extension này.

**Bản vá engine** (file `foxy_web_shader.patch`, chỉ có tác dụng khi build cho web, gồm luôn bản vá 09/12):
- `drivers/gles3/shader_gles3.cpp/.h`:
  - Tách `_compile_specialization` làm hai bước:
    - `_begin`: chỉ ra lệnh dịch / link, không đọc kết quả;
    - `_finish`: đọc trạng thái dịch, link và vị trí uniform.
  - Bản desktop vẫn gọi hai bước liền nhau, kết quả như cũ.
  - Khi chế độ song song đang bật mà gặp biến thể chưa dịch, engine:
    1. ra lệnh dịch;
    2. bỏ qua lệnh vẽ đó;
    3. mỗi khung kiểm tra `COMPLETION_STATUS_KHR`, xong cái nào thì `_finish` cái đó.
  - Khi chế độ song song đã tắt mà vẫn gặp biến thể đang dịch dở, engine chờ dịch xong rồi vẽ ngay (giống cũ).
    Vì vậy lúc đang chơi không bao giờ có vật hiện trễ.
- Chế độ song song bật/tắt theo từng loại shader, bằng ProjectSettings mà game đặt lúc chạy:
  - `rendering/gl_compatibility/foxy_async_shader_compile`: shader vật liệu 3D;
  - `rendering/gl_compatibility/foxy_async_particle_compile`: shader xử lý hạt.
- Engine tự bật extension khi khởi động:
  - Trình duyệt có extension: console in `Foxy: KHR_parallel_shader_compile enabled.`, engine đặt cờ
    `rendering/gl_compatibility/foxy_async_shader_compile_supported`.
  - Không có (ví dụ Firefox): game tự dùng cách cũ.
- Số shader còn đang dịch được báo qua
  `RenderingServer.get_rendering_info(RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)`. Renderer Compatibility
  vốn luôn trả 0 ở đây; bản vá dùng chỗ này để không phải thêm API mới.

**Phía game** (`shader_warmup.gd`, `shader_warmup_data.gd`):
- Lúc warmup (màn tải còn phủ đen), game bật chế độ song song và vẽ hết các lô bản sao để ra lệnh dịch.
- Sau đó game chờ số shader đang dịch về 0 (tối đa `async_wait_timeout` = 120 s) rồi tắt chế độ song song và mở màn.
- Thanh tải chia đôi: nửa đầu ra lệnh dịch, nửa sau chờ dịch xong.
- Thông số mới trong `ShaderWarmupData`:
  - `async_compile` (bật);
  - `async_particles` (tắt, xem bảng đo);
  - `async_wait_timeout`.
- Shader hạt dịch kiểu cũ thì mỗi lô chỉ được 1 shader hạt mới (`web_max_new_shaders`), để mỗi lần đứng hình chỉ có
  một shader hạt.
- Bản Windows / Mac và template chính thức không có cờ `..._supported`, nên chạy y như trước.

**Kết quả đo** (11/12/2026, Chrome headless, GPU Intel UHD thật, cache trống, mỗi dòng là một lượt):
- A, B, C dùng cùng một bản xuất của game (đã có code warmup mới), chỉ đổi template. Template cũ không có cờ
  `..._supported`, nên ở bản A code mới tự tắt, chạy như cách cũ.
- D xuất lại sau khi thêm ô `async_particles` và giới hạn 1 shader hạt mỗi lô. Dòng cuối là bản D bật
  `async_particles` qua URL, không xuất lại.

| Bản | Hub: chơi được | Hub: đứng hình lúc warmup | Hub: khung dài nhất | Gió tier 1: chơi được | Gió: đứng hình lúc warmup | Gió: khung dài nhất |
|---|---|---|---|---|---|---|
| A. Template 09/12 (cũ), lượt 1 | 25 s | 17,1 s | 2,6 s | 43 s | 31,7 s | 2,6 s |
| A, lượt 2 | 24 s | 16,5 s | 2,8 s | 42 s | 31,1 s | 3,2 s |
| A, lượt 3 | 25 s | 17,4 s | 2,5 s | 44 s | 32,7 s | 2,9 s |
| A, lượt 4 | 22 s | 14,7 s | 2,2 s | 40 s | 28,6 s | 2,4 s |
| B. Song song shader 3D, chưa giới hạn shader hạt mỗi lô, lượt 1 | 21 s | 15,7 s | 4,0 s | 33 s | 19,8 s | 6,6 s |
| B, lượt 2 | 19 s | 13,7 s | 2,9 s | 28 s | 17,0 s | 3,9 s |
| C. Song song cả shader hạt, lượt 1 | 28 s | 6,7 s | 1,0 s | 37 s | 9,7 s | 1,5 s |
| C, lượt 2 | 28 s | 6,1 s | 1,4 s | 38 s | 10,6 s | 2,9 s |
| **D. Bản chọn: song song shader 3D, mỗi lô 1 shader hạt**, lượt 1 | **17 s** | 11,8 s | 2,5 s | **25 s** | 15,1 s | 3,5 s |
| **D**, lượt 2 | **17 s** | 11,4 s | 2,4 s | **24 s** | 13,0 s | 3,5 s |
| D với `async_particles` bật (giống C) | 26 s | 4,2 s | 1,4 s | 33 s | 8,8 s | 2,8 s |

- **Bản chọn (D) so với bản cũ đo cùng ngày:**
  - Hub: trung bình 24 s → 17 s (−29%);
  - Gió tier 1: trung bình 42 s → 24,5 s (−42%);
  - thời gian đứng hình trong lúc warmup giảm khoảng một nửa;
  - khung dài nhất gần như không đổi (2,2–3,5 s, do một shader hạt).
- Thời gian dịch shader vật liệu 3D bị chặn trên luồng chính giảm từ 7,7–9,0 s (Hub) và 18,3–19,9 s (Gió) **về 0**.
- Shader dịch sau khi mở màn không đổi: Hub 6 chương trình / 0,6–0,8 s, Gió 5 / 0,8–1,0 s.
- **Vì sao không bật song song cho shader hạt (C):**
  - Màn tải gần như không đứng (4–10 s thay vì 11–15 s), nhưng vào khu **lâu hơn** 9 s.
  - Đo thêm thì thấy 4 shader hạt nặng (mỗi cái 2,2–2,5 s nếu dịch kiểu cũ) bị Chrome dịch sau cùng và rất chậm, tới
    giây 19–25 của warmup mới xong.
  - Đã thử ép trang vẽ 10 khung/giây trong lúc warmup để nhường CPU: không nhanh hơn (Hub 29 s), nên nguyên nhân
    không phải việc vẽ.
  - Engine chỉ hỏi trạng thái khoảng 3 ms mỗi giây, nên cũng không phải do hỏi nhiều.
  - Giữ thành ô `async_particles` để bật lại nếu sau này Chrome dịch nhanh hơn.
- Số đo bản cũ hôm nay (22–25 s, 40–44 s) thấp hơn số ngày 09/12 (30 s, 50 s), vì project đã đổi thêm và máy chạy khác
  lúc. Vì vậy chỉ so các bản đo **cùng ngày**.
- **Hình ảnh:**
  - Hub, ảnh chụp sau khi vào khu: lệch 0,45% điểm ảnh, đều ở vật đang chuyển động (quả cầu, NPC).
  - Gió: vật liệu, đèn, bóng, nước giống nhau. Lệch 30% điểm ảnh là do con cáo đi xa hơn vài điểm ảnh ở lượt thử chém /
    đi, nên camera lệch theo.
  - Console không có lỗi hay cảnh báo nào từ game. Có cảnh báo "Không lưu được ... vào bộ nhớ đệm" ở cả bản cũ lẫn bản
    mới, do ổ D gần đầy lúc đo.
- **Chưa kiểm tra:**
  - Safari trên Mac / iPhone: theo bảng hỗ trợ thì Safari có extension, nhưng chưa chạy thử;
  - Firefox: không có extension, theo code sẽ tự dùng cách cũ, chưa chạy thử;
  - điện thoại thật;
  - itch.io thật.

---

## 3. Dịch shader (warmup): nguyên nhân chính làm vào khu lâu và giật

**Vì sao chậm:** mỗi tổ hợp vật liệu + kiểu đèn + bóng là một chương trình shader riêng. Không dịch trước thì giật giữa
trận (lần đầu chém, thổi gió, quái chết...).

### 3.1 Đã làm
- **ShaderWarmup** [main, 21/10]: vẽ thử mọi vật liệu lúc màn còn đen.
- **Chia lô warmup** [main, Tom 30/11]: 16 bản sao/lô, 2 frame/lô, có thanh tiến trình.
- **Ẩn khu lúc warmup** [main, Tom 30/11]: camera chỉ thấy bản sao (layer 19).
- **Bỏ turbulence hạt lửa** [main, Tom 30/11]: shader hạt có turbulence dịch 22–48 s mỗi cái trên WebGL.
- **Lô warmup tự co giãn theo thời gian frame** [main]: frame vượt `frame_budget_ms` (500 ms) thì lô sau nhỏ lại; nhanh
  thì gấp đôi.
- **Lô tối đa 128 trên PC, web giữ 16** [main, 05/12]: ô `ShaderWarmupData.web_batch_size`.
  - Map Gió: 116 lô → 21 lô.
  - Warmup khi nạp lại map Gió: 2,2–4,6 s → 0,4–0,5 s.
- **Warmup dịch đúng biến thể đèn** [main, PR #157, 09/12]:
  - Lỗi: warmup giới hạn `cull_mask` của camera vào layer bản sao. Godot bỏ hẳn đèn có hướng có `layers` nằm ngoài
    `cull_mask` của camera (`renderer_scene_cull.cpp`), nên bản sao được vẽ không có mặt trời.
  - Hậu quả: warmup dịch nhầm biến thể "không mặt trời". Biến thể thật (mặt trời + bóng PSSM 4 tầng + PCF) bị dịch ở
    khung đầu sau khi tắt màn tải, nên thanh tải đầy rồi game vẫn đứng thêm 15–24 s.
  - Sửa: lúc warmup, thêm probe layer cho đèn có hướng rồi trả lại sau. Vật được đèn omni / spot chiếu tới (AABB giao
    nhau, `light_cull_mask` khớp) thì bản sao thêm layer riêng theo loại đèn. Đèn tạm chỉ chiếu layer đó.
  - Kết quả Hub: shader dịch sau khi thanh tải đầy giảm từ 30 chương trình (15,6–24,4 s) xuống 6 chương trình (0,7 s).
- **Chỉ warmup thứ người chơi dùng được** [main, PR #157]: `ShaderWarmupRequirement`.
  - Hiệu ứng kỹ năng / nguyên tố / charm / đòn đánh quái chỉ dịch khi người chơi có thứ đó. Nhận giữa chừng thì dịch bổ
    sung.
  - Hub có cấu hình warmup riêng.
- **Chia lô theo số shader mới** [main, PR #157]: `web_max_new_shaders = 1`, desktop không giới hạn.
  - Mỗi lô chỉ chứa tối đa 1 shader chưa dịch, nên màn tải không đứng quá lâu.
  - Khung đứng lâu nhất còn khoảng 4 s.
- **Quà vào khu cấp trước warmup** [main, PR #157]: trước đây Kiếm Lửa được tặng *sau* khi màn sáng, nên 12 chương trình
  hiệu ứng lửa bị dịch ngay đầu màn. Giờ cấp trước warmup; banner "Vũ khí mới" vẫn hiện sau khi màn sáng.
- **Warmup dịch song song trên web** [chưa commit, 11/12]: cần template vá engine lần 2 (mục 2.6).
  - Vào Hub: 24 s → 17 s.
  - Vào Gió tier 1: 42 s → 24,5 s.
- **Shader cache trên PC**: lần đầu mở game, warmup map Gió mất 14,4 s; các lần sau 4,7 s. Godot lưu shader đã dịch ở
  `user://shader_cache` (khoảng 240 MB).

### 3.2 Phân tích thời gian dịch theo loại shader (Hub + Gió, 1224 shader, đo 04/12, trước bản vá engine)

| Loại | Số shader | Tổng | Trung bình | Lâu nhất |
|---|---|---|---|---|
| Vật liệu có ánh sáng (lit) | 199 | 135 s (53%) | 0,68 s | 3,9 s |
| Vật liệu không ánh sáng (unshaded) | 970 | 63 s (25%) | 0,07 s | 0,4 s |
| Pass bóng / depth | 33 | 50 s (20%) | **1,5 s** | 3,9 s |
| Pass bóng đèn chính (4 tầng) | 22 | 5 s | 0,25 s | 0,3 s |

---

## 4. Tải dữ liệu bản web

- **Chia gói theo khu** [main, PR #141, 04/12]:
  - Trước menu chỉ tải `core.pck` (script, menu, dữ liệu dùng chung).
  - Gói Hub → Gió → Lửa → Băng tải ngầm lần lượt sau khi vào menu.
  - Vào khu mà gói chưa tải xong thì hiện thanh "Đang tải dữ liệu khu vực x / y MB".
  - Công cụ: `dev/tools/web_packs/` (chia gói, kiểm bản xuất). Unit test: `tests/project/web_packs/` (TC1–TC11).
  - Bản 09/12: core 46,7 MB, hub 26,6 MB, gió 74,6 MB, lửa 35,8 MB, băng 2,8 MB.
- **Bộ nhớ đệm trình duyệt (Cache API)** [main]: gói đã tải được giữ theo mã phiên bản (sha1 nội dung); có bản mới thì
  tự xoá bản cũ.
- **Gửi `.pck` thường, để CDN itch tự gzip** [main]: đã đo header thật của itch, nhỏ hơn nén sẵn.
- **Texture đền giới hạn 1024²** [main]: ảnh hưởng cả bản desktop; đã so ảnh trước và sau.
- **Gộp bảng UID** [main]:
  - Lỗi: khi chia gói, bảng UID của gói phụ bị bỏ, 22 texture đền báo "Invalid UID".
  - Sửa: gộp bảng UID của mọi gói vào core. Test TC11 bắt được lỗi khi tắt phần gộp.

## 5. Bản build (Windows / Mac / Web)

- **Xoá file rác** [main, 02/12]: quét bằng đồ thị phụ thuộc của Godot, xoá 511 file không dùng (~109 MB).
- **Preset export** [main]: `exclude_filter` bỏ `tests/*`, `output/*`, công cụ dev, ảnh concept / preview.
- **Nén texture ETC2/ASTC** [main, 01/12]: bản macOS (chip Apple M) cần.
- **Bỏ `print` dò lỗi** trong code chạy thường xuyên [main]: trên web mỗi `print` là một lần ghi console.
- **Sửa lỗi export release** [main, 05/12]: `@export PackedStringArray = []` làm mất giá trị đã lưu trong bản release,
  đổi sang `PackedStringArray()`.

## 6. Tải map và hiệu năng trên PC

- **Tách map Gió thành 3 scene theo tier** [main, 05/12]:
  - Vào khu: 6,5–7,0 s → 3,9–4,3 s.
  - `ZoneSeam` nối các tier; save cũ vẫn dùng được nhờ `ZoneRedirect`.
  - Tải ngầm tier kế có code nhưng đang tắt, vì khi bật thì thoát game bị crash / treo 4/60 lần.
- **Giữ sẵn prefab player, tải song song với khu** [main, 05/12]: trước đây mỗi lần vào khu / hồi sinh phải tải lại
  `player.tscn` trên luồng chính, đứng hình 2,8 s.
- **Quái ngủ khi ra khỏi màn hình** [main, 05/12, `OffscreenSleep` trong `enemy.tscn`]:
  - Chỉ áp dụng cho quái chưa phát hiện player.
  - Vật lý mỗi tick ở map Gió giảm khoảng 40–60%.
- **Sàn sụp, hurtbox, bóng dưới chân tắt xử lý mỗi frame khi rảnh** [main, 05/12]: hành vi giữ nguyên.
- **Tắt bóng mesh nhỏ** [main, Tom 30/11]: `SmallShadowFilter` tắt bóng mesh nhỏ hơn 1,5 m lúc nạp khu. Ở Tier 1,
  bóng nắng chiếm khoảng 75% draw call.
- **Gương phòng Ly** [main, Tom]: chỉ render khi người chơi ở trong phòng.
- **Dừng animation ngoài màn hình** [main, Tom]: `VisibleOnScreenEnabler3D` cho khỉ và người lái đò.
- **Tối ưu bóng đổ, ẩn tầng 1/2** [main, 30/10].
- **Số đo máy tính** (1280×720, trung vị 5 lần):
  - Game nghẽn ở số điểm ảnh: vẽ nửa độ phân giải giảm 4–20 ms.
  - Tắt bóng đổ giảm 5 ms (Gió), 11 ms (tier 2 Lửa).
  - Không áp dụng, vì không giảm chất lượng hình theo yêu cầu "đồ hoạ phải đẹp".
- **Đã thử và loại:**
  - tắt bóng phông nền Hub (mất bóng lớn trên biển mây);
  - tải nhiều luồng `use_sub_threads` (chậm hơn);
  - bản web đa luồng (lag hơn, tải lâu hơn).

## 7. Lỗi chỉ có trên web (đã sửa)

- **`instance uniform`** [main]: phần lớn tia laser biến mất trên web. Sửa cùng cách cho đạn linh hồn Ashwing.
- **Lớp phủ màn hình của bệ học kỹ năng** [main, 08/12]: bỏ lớp phủ gây lỗi trên web.

## 8. Việc còn treo [đề xuất]

1. **Gộp shader StandardMaterial3D**: mỗi bộ tính năng khác nhau là một shader riêng (Hub 16 bộ, Gió 11); nhiều bộ chỉ có
   1–2 vật dùng. So ảnh từng điểm ảnh trước và sau.
2. **Nền mây Hub** (`temple_backdrop`, 112k tam giác, một mesh dài 470 m):
   - LOD gần như luôn ở mức 0, và mesh nằm trong cả 4 tầng bóng.
   - Cách làm: cắt thành nhiều mảnh.
3. **Builder phòng Gió**: sinh LOD cho mesh gộp (404k trên 603k tam giác của Gió tier 1 không có LOD).
4. **Tắt bóng vật nhỏ phát sáng / trong suốt**, chờ duyệt: hạt va chạm, VFX băng của gấu, rune phát sáng, mũi tên vàng,
   mắt quái, ô cảnh báo bẫy gai, đèn lồng NPC, sương / thác / tia sáng ở Hub.
5. Cụm frame 120–150 ms ở map Gió: chưa rõ nguyên nhân (không do quái).
6. Boss chỉ tải khi trận bắt đầu (~2 s tải).
7. Chưa thử Safari / Firefox / máy yếu / mạng chậm. Bản vá dịch song song (mục 2.6) càng cần thử Safari trên Mac, vì
   đây là chỗ hôm 08/12 từng có lỗi chỉ xảy ra trên Mac.
8. Bản vá dịch song song cho bản `.exe` / `.app`: chưa làm. Lợi ít, vì desktop đã có shader cache: chỉ lần mở đầu tiên
   nhanh hơn.

## 9. Cách đo đã dùng (để làm lại)

- **Chrome headless qua DevTools Protocol**:
  - hồ sơ tạm mới mỗi lượt (cache trống);
  - cờ `--headless=new --enable-gpu --use-angle=d3d11`;
  - kiểm GPU thật bằng `WEBGL_debug_renderer_info`.
- **Bộ đo chèn vào `index.html` bản thử** (không vào bản phát hành):
  - bọc `linkProgram` / `getProgramParameter` để ghi thời gian dịch từng chương trình;
  - đếm lệnh vẽ theo chương trình;
  - đo khung đứng bằng `requestAnimationFrame`.
- **Bẫy:** tab hoặc cửa sổ bị che thì Chrome hạ `requestAnimationFrame` còn 1 Hz → số đo sai. Chạy lần lượt, không song
  song.
- **Server thử giống itch:** tự gzip `.pck` / `.wasm` / `.js`, trả 404 khi thiếu file.
- **So A/B:** clone repo ra ổ D, checkout commit cũ, export, đo cùng điều kiện.
- **Bản PC:** script đo chạy bằng `godot --path . -s probe.gd` với `APPDATA` riêng.
- **Đo bản vá dịch song song (11/12):** bọc thêm `getProgramParameter(COMPLETION_STATUS_KHR)` để đếm số lần hỏi và
  số chương trình xong theo từng giây. Thử ép trang vẽ chậm bằng cách bọc `requestAnimationFrame`. Đổi
  `async_particles` qua URL (`?ap=1`) bằng autoload đo tạm, để đo hai cách trên cùng một bản xuất. Bản cũ và bản mới
  chạy xen kẽ, không song song.
- **Bản release:** không chạy được script `-s`. Phải chép project, đặt scene đo làm main scene trong bản chép, rồi export.
