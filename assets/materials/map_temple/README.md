# Vật liệu màu phẳng của Hub

Màu albedo cố ý đậm: nắng Hub (1.5) chiếu gần thẳng lên các mặt phẳng lớn, albedo `#665A44` đã ra pixel kem `#DBD0B2` trên màn hình (đo 12/2026). Màu kem sáng hơn sẽ cháy trắng.

Thay cho vật liệu texture ảnh chụp trong model `assets/models/map_temple/`, để Hub cùng phong cách low-poly màu phẳng với khu Bãi Tập và map Gió. Gắn vào model qua `_subresources` trong file `.gltf.import` (dùng vật liệu ngoài), không sửa file `.gltf`.

| File | Thay cho | Màu | Dùng ở |
|---|---|---|---|
| `stone/paving.tres` | TH_Paving | `#6D5C3C` | Gạch lát bậc thang, bệ, sân đảo: cùng tông sàn |
| `stone/block.tres` | TH_Block | `#625037` | Đá khối lan can, cầu, khung cổng: kem đậm hơn sàn để tách khối |
| `terrain/rock.tres` | TH_Rock | `#5A4630` | Mặt dưới đảo nổi: đất đá ấm |
| `terrain/farrock.tres` | TH_FarRock | `#4E4A40` | Vách núi xa: xám ấm nhạt, lùi về sau |
| `palace/windwall.tres` | TH_WindWall | `#7A705A` | Tường cung Gió: cẩm thạch ngà |
| `palace/firewall.tres` | TH_FireWall | `#1C1614` | Tường cung Lửa: đá đen ấm |
| `palace/thunderwall.tres` | TH_ThunderWall | `#2A2238` | Tường cung Sét: đá tím |
| `terrain/cloud.tres` | TH_Cloud | `#6E6B66` | Biển mây: trắng ngà |

## Bản low-poly (12/2026)

Theo cách làm của Death's Door: một tông đá ấm nhiều bậc sáng, hoa văn rõ, màu khác chỉ có đồng và ánh nguyên tố.

| File | Thay cho | Dùng ở |
|---|---|---|
| `stone/lowpoly.tres` | TL_Stone | Sân, bệ, quả cầu vòng, bốn cổng, lan can, cầu, đảo |
| `stone/lowpoly_glow.tres` | TL_Glow | Lõi cầu, ngọc, mạch năng lượng. Không nhận nắng; `albedo_color` là độ sáng chung, hạ xuống nếu thấy chói |

Màu nằm ở **màu đỉnh** của model: đổi bảng màu ở đầu `assets/models/map_temple/source/build_temple_lowpoly.py` rồi xuất lại. Giữ albedo của `lowpoly.tres` là trắng vì nó nhân lên mọi màu. Giữ `shading_mode` = Per-Vertex: mặt phẳng nên nhìn y hệt tính theo từng điểm ảnh mà nhanh hơn khoảng 3 ms mỗi khung hình (đo ở 1920x1080, MX230).

Các file khác trong bảng đầu vẫn dùng cho cung điện và đảo xa.
