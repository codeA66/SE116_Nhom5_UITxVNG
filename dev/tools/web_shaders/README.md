# Shader dịch trước cho bản web

Trình duyệt dịch 80-230 shader mỗi khu, mất 10-30 giây nếu đợi tới lúc vào khu. Trang web dịch sẵn chúng khi còn đang
tải dữ liệu và khi người chơi ở menu, theo danh sách trong thư mục này.

| File | Việc |
|---|---|
| `web_shaders.json.gz` | Danh sách mã shader của từng khu. `package_web_itch.py` tự kèm vào gói. Không sửa tay |
| `capture_web_shaders.mjs` | Chạy game trong Chrome, ghi lại danh sách, hoặc đo thời gian vào khu (`--measure`) |
| `probe.gd`, `inject_probe.gd` | Script điều khiển game lúc ghi / đo. Chỉ nằm trong gói tạm, không vào bản phát hành |

Phần chạy trong trang: `autoload/web_pack_loader/shader_pool.js`. Phần game báo cho trang: `web_shader_pool.gd` cùng chỗ.

## Khi nào phải ghi lại

Khi thêm khu, thêm hoặc sửa nhiều vật liệu, hiệu ứng, shader, đổi loại đèn của khu, hoặc nâng phiên bản Godot. Quên thì
game vẫn đúng hình, chỉ vào khu chậm dần lại vì shader mới không có trong danh sách.

Dấu hiệu danh sách cũ: chạy `--measure`, dòng `kho` có `miss` tăng nhiều (ngay sau khi ghi: khoảng chục).

## Cách ghi (Windows, cần Node 22+, Chrome, Godot đang tắt)

Đã có thư mục `D:/FoxyWeb_vN` xuất và chia gói xong theo `docs/export_build_guide.md`:

```bash
python dev/tools/package_web_itch.py D:/FoxyWeb_vN D:/tam.zip
mkdir D:/tam && unzip -q D:/tam.zip -d D:/tam
node dev/tools/web_shaders/capture_web_shaders.mjs D:/tam --godot "<Godot console>"      # khoảng 12 phút, đừng dùng máy
python dev/tools/package_web_itch.py D:/FoxyWeb_vN D:/FoxyWeb_itch_vN.zip                 # đóng gói lại với danh sách mới
```

Đo: thêm `--measure`. `--route --mbps 50` là đường đi của người chơi mới với mạng 50 Mbps.

Thêm khu mới: thêm đường dẫn vào `ROUTE` đầu `capture_web_shaders.mjs`, đúng chỗ trên đường chơi.

## Giới hạn cần nhớ

- **Hạt có va chạm hoặc lực hút** (`GPUParticlesCollision*`, `GPUParticlesAttractor*`) **không chạy trên web**:
  `shader_pool.js` cắt phần đó khỏi shader hạt vì game không dùng. Muốn dùng thì xoá `UNUSED_PARTICLE_CODE` rồi ghi lại
  danh sách; mỗi shader hạt sẽ tốn thêm khoảng 2 giây để dịch.
- Không dịch ngầm khi đang chơi: đã đo, khung hình tụt từ 18 xuống 95 ms.
- Trình duyệt không có `KHR_parallel_shader_compile` (Firefox) thì không dịch trước, chỉ được phần cắt shader hạt.
