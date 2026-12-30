# Sổ tay level design chuyên nghiệp cho Foxy

Cập nhật 29/12/2026. Tài liệu này gom cách làm level của người trong nghề và đổi ra việc cụ thể cho game mình.

**Dùng khi nào:** trước khi thiết kế một map, một phòng, một trận đánh hay một câu đố mới.

**Thứ tự ưu tiên khi các tài liệu nói khác nhau:**

1. `docs/map_building_rules.md`: luật bắt buộc.
2. `docs/level_design_guide.md`: những gì nhóm đã chốt.
3. File này: phương pháp và gợi ý. Không thay được hai file trên.

**Cách đọc:** số trong ngoặc vuông như [2] là nguồn ở mục 13. Dòng ghi **Foxy** là phần tự suy ra cho game mình từ nguồn và
số đo, không phải lời của nguồn. Số ghi *đề xuất* là điểm bắt đầu để thử, chưa kiểm chứng bằng playtest.

---

## 1. Mười điều cần nhớ

1. **Bắt đầu từ cảm xúc.** Chọn người chơi phải thấy gì (tò mò, sợ, hả hê), rồi mới chọn cơ chế và hình khối [1].
2. **Level sinh ra để khoe cơ chế** của game, không phải để khoe cảnh [1].
3. **Nói rõ phải làm gì, đừng ép làm cách nào** [1].
4. **Mỗi khu dạy một điều mới**, hoặc cho điều cũ một cách dùng mới [1].
5. **Dựng khối xám và chơi thử trước khi làm đẹp.** Làm đẹp sớm thì lỗi bố cục bị đóng cứng, sửa rất tốn [2].
6. **Vẽ sơ đồ khoá – chìa trước khi vẽ phòng** [5].
7. **Căng rồi phải nghỉ.** Xen đoạn mạnh với đoạn nhẹ [3].
8. **Người chơi phải nhìn được trận đánh trước khi lao vào** [7].
9. **Kể bằng cảnh, chừa chỗ cho người chơi tự hiểu** [1].
10. **Ngồi xem người khác chơi và im lặng.** Chỗ họ lạc là lỗi của level [4].

---

## 2. Quy trình tám bước

Mỗi bước có một "cửa": chưa qua thì chưa làm bước sau. Thứ tự gốc theo [2], cột "Qua cửa khi" viết cho nhóm mình.

| Bước | Làm gì | Qua cửa khi |
|---|---|---|
| 1. Mục tiêu | Viết 1–3 câu: người chơi cảm thấy gì, học gì, nhận gì | Người khác đọc xong kể lại đúng ý |
| 2. Sơ đồ khoá – chìa | Vẽ các khoá, chìa, trận, phần thưởng và mũi tên phụ thuộc (mục 5) | Không có khoá nào cần chìa nằm sau chính nó |
| 3. Bảng nhịp | Liệt kê từng đoạn và độ căng 1–5 (mục 4) | Không có 3 đoạn căng liền nhau |
| 4. Mặt bằng | Vẽ 5–10 hình nhỏ thật nhanh, chọn 1, vẽ sơ đồ phòng rồi mới vẽ mặt bằng [2] | Có đường chính, đường phụ, đường tắt, chỗ đặt checkpoint |
| 5. Khối xám | Dựng bằng khối đơn giản trong Godot, có va chạm thật, có hình người đúng cỡ [2] | Đi bộ từ đầu tới cuối được bằng player thật |
| 6. Chơi thử | Tự chơi, rồi nhờ người chưa biết map chơi (mục 11) | Người lạ qua được mà không cần nhắc |
| 7. Ánh sáng, cơ chế | Đèn dẫn đường, cổng, câu đố, trận đánh | Mọi cửa và lối ra đọc được từ camera game |
| 8. Làm đẹp, kiểm tra | Thay khối bằng model, kể chuyện bằng cảnh | Đủ mục 6 của `map_building_rules.md` |

- Phần lớn bản khối xám **trượt lần chơi thử đầu tiên**, lỗi hay gặp nhất là sai tỉ lệ [2]. Đó là chuyện bình thường.
- Phòng quá rộng thì xoá bớt và ép lại, đừng lấp đồ trang trí vào cho đỡ trống [2].
- Mặt bằng trên giấy không chứng minh được level chạy tốt. Chỉ bản chơi được mới chứng minh [2].

**Foxy:** map làm chung nhiều người, nên bước 1–4 phải viết ra file `docs/map_<tên>/` để người khác không phải đoán.

---

## 3. Số đo của Foxy

Người làm nghề đo nhân vật trước rồi mới vẽ phòng [2]. Bảng này lấy từ thông số trong project ngày 29/12/2026.
**Đổi thông số thì phải sửa lại bảng.**

| Thứ | Số đo | Lấy từ |
|---|---|---|
| Thân Foxy | cao 1,8 m, rộng 0,7 m | `entities/_base/character.tscn` |
| Tốc độ chạy | 6 m/s | `movement_stats.gd` |
| Một cú lăn | khoảng 3,5 m trong 0,28 s | tính từ `foxy_player.gd` và `dash.tres`, chưa đo trong game |
| Tầm hộp kiếm | tới khoảng 1,65 m trước người, chưa kể đoạn lao tới | hộp `Hitbox` trong `player.tscn` |
| Tầm phát hiện của quái thường | từ 7 đến 30 m, giữa là 10 m | 19 file trong `resources/enemies/` có ghi riêng, không tính boss; quái không ghi thì dùng 7 m |
| Tầm quái bỏ đuổi | giữa là 18 m | như trên |
| Tầm ra đòn của quái thường | từ 1,6 đến 18 m, giữa là 5,2 m | như trên |

### Vùng sàn camera nhìn thấy

Tính từ góc cúi 50°, FOV 30°, màn 16:9, Foxy ở giữa khung. Chưa tính độ trễ và phần nhìn trước của camera.

| Map | Bề ngang tại Foxy | Lên phía trên màn hình | Xuống phía dưới màn hình |
|---|---|---|---|
| Camera 38 m (mặc định) | khoảng 36 m | khoảng 17 m | khoảng 11 m |
| Camera 32 m (map Lửa) | khoảng 30 m | khoảng 14 m | khoảng 9 m |

**Foxy, suy ra từ hai bảng trên:**

- **Phía dưới màn hình là phía mù.** Quái bắn xa hơn 9–11 m mà đứng phía đó sẽ đánh trúng khi người chơi chưa thấy nó.
  Đặt quái tầm xa ở phía trên hoặc hai bên màn hình.
- **Cho người chơi đi từ dưới lên trên màn hình** khi muốn họ thấy trước trận đánh, boss hay cảnh đẹp.
- **Lối đi có đánh nhau rộng ít nhất 4 m** (*đề xuất*): vừa một cú lăn và khớp lưới 4 m đang dùng.
- **Phòng đánh thường 16–24 m mỗi chiều** (*đề xuất*): cả trận gần như nằm gọn trong khung hình.
- **Đi bộ không có gì xảy ra không quá 10 giây**, tức khoảng 60 m (*đề xuất*).
- Tường và vật cao ở phía dưới màn hình sẽ che Foxy. Phía đó dùng tường thấp hoặc lan can.
- Nên có một scene đo cỡ đặt sẵn cửa, cầu thang, hành lang, phòng đánh để đi thử sau mỗi lần đổi thông số [2].

---

## 4. Nhịp của map

### 4.1. Bốn bước dạy một cơ chế

Cách Nintendo làm Super Mario, thường gắn với đạo diễn Koichi Hayashida [8][9]:

| Bước | Ý nghĩa | Ví dụ: phòng Tốn, tier 3 map Lửa |
|---|---|---|
| 1. Giới thiệu | Gặp cơ chế ở chỗ an toàn | Nhận lửa ở đầu phòng, cửa mở, chưa có gió |
| 2. Phát triển | Dùng lại, khó hơn chút | Cụm gió 1: nấp sau bình phong mà đi |
| 3. Lật | Bắt nghĩ khác về nó | Ngã rẽ có đuốc bẫy, hướng gió đổi |
| 4. Kết | Kiểm tra mọi thứ vừa học | Hai bình phong lệch nhịp, đuốc bắt buộc, rồi thắp bệ |

Cột ví dụ là cách đọc phòng Tốn theo khung này, không phải tài liệu gốc của phòng.

### 4.2. Đường độ căng

- Mở đầu chậm, xen cao và thấp [3].
- Trận cuối **không nhất thiết phải khó nhất**. Nó cần trọn vẹn nhất [3].
- Mỗi map có ít nhất một "cảnh lớn" (boss, câu đố lớn, đấu trường), và chọn cỡ mà nhóm làm xong được [3].
- Làm thử nhiều trận và câu đố rời nhau, giữ cái hay nhất rồi mới xếp thành map [3].

Mẫu bảng nhịp:

| Đoạn | Người chơi làm | Học hoặc nhận | Căng (1–5) |
|---|---|---|---|
| Cổng vào | Đi, nhìn thấy boss từ xa | Biết mục tiêu | 1 |
| Phòng 1 | Gặp 1 loại quái | Học đòn của nó | 2 |
| Phòng 2 | Câu đố dùng cơ chế mới | Học cơ chế | 2 |
| Phòng 3 | 2 loại quái phối hợp | Ghép hai điều đã học | 4 |
| Chỗ nghỉ | Cảnh truyện, đường tắt về checkpoint | Thở, hiểu thêm chuyện | 1 |

---

## 5. Khoá và chìa

**Khoá** là bất cứ thứ gì chặn đường. **Chìa** là bất cứ thứ gì mở được nó: vật phẩm, kỹ năng, điều vừa học, hay việc vừa làm [5].

Cách vẽ [5]: mỗi khoá, chìa, trận là một ô. Vẽ mũi tên từ A tới B khi **phải có A mới làm được B**. Vị trí ô trên giấy không quan trọng.

Ví dụ tier 2 map Lửa:

```
Phòng 3 (trận mở màn) ─┬─► nhánh Bắc  ─► mảnh 1 ─┐
                       ├─► nhánh Đông ─► mảnh 2 ─┼─► bệ đá phòng 3 ─► tháp ─► Voi
                       └─► nhánh Nam  ─► mảnh 3 ─┘
                           (phòng 10: tuỳ chọn, có bùa)
```

Nhìn sơ đồ để trả lời:

- **Người chơi có được chọn không?** Sơ đồ là một đường thẳng thì ngõ cụt quanh co vẫn không tạo ra lựa chọn thật [5].
- **Có chỗ nào không bao giờ tới được không?** [5]
- **Phải đi lại bao xa?** Sơ đồ không cho biết điều này, phải đặt nó chồng lên mặt bằng [5].

**Khoá cứng và khoá mềm** [5]: khoá cứng bắt buộc phải có chìa. Khoá mềm chỉ gợi ý, ví dụ một con quái mạnh chặn đường mà người giỏi vẫn qua được.

**Foxy:**

- Cho thấy khoá trước, lấy chìa sau, lối về ngắn hơn lối đi.
- Dash là cú né nên không dùng làm chìa. Người chơi không nhảy được nên không có khoá kiểu "nhảy qua khe".
- Kiểm tra kẹt: đứng ở **mọi** chỗ, với **mọi** thứ tự nhặt chìa, người chơi còn đường đi tiếp không? Thử cả lúc vừa hồi sinh.

---

## 6. Dẫn đường mà không cần mũi tên

Người chơi cần biết **mình đang ở đâu** và **đi tiếp hướng nào** [6]. Dùng gợi ý nhẹ trước, chơi thử thấy lạc mới tăng lên [6]:

| Mức | Cách làm |
|---|---|
| Nhẹ | Hoa văn sàn, tiếng vọng, một chi tiết lạ |
| Vừa | Ánh sáng, màu, bố cục, biển báo trong thế giới |
| Mạnh | Vật phẩm rải dẫn đường, cảnh cắt, quái đuổi |
| Chặn hẳn | Tường, vực, mục tiêu trên HUD |

- Người chơi nhìn về hướng đang đi, và ít khi nhìn lên nếu không có gì kéo mắt [6].
- Mắt bắt được thứ **khác biệt**: màu, hình, ánh sáng, chuyển động [6]. Mọi thứ cùng nổi thì không có gì nổi.
- Death's Door bỏ hẳn bản đồ để người chơi tự nhớ thế giới qua các mốc. Tác giả thừa nhận làm mốc với camera chéo khó hơn [10].

**Foxy:** camera nhìn xuống nên tháp cao ở xa không giúp được nhiều. Mốc phải nằm **trên mặt sàn hoặc thấp ngang tầm mắt camera**:
màu sàn, vũng sáng, tượng lớn, dòng nước, vết cháy. Mỗi phòng có **một** mốc không giống phòng nào khác.

---

## 7. Phòng đánh

### 7.1. Mặt bằng

- Game cận chiến hợp với phòng **trống, phẳng, biên rõ**. Vật thấp ngang hông cắt ngang combo là thứ gây bực nhất [11].
- Quái thường đứng giữa người chơi và lối ra. Lối ra mở khi trận xong [11].
- Muốn khó hơn hay dễ hơn, đổi mặt bằng trước khi đổi máu quái: thêm hướng bị đánh, cho quái đứng cao, cho quái đi vòng sau lưng [12].

### 7.2. Lỗi đứng ở cửa

Người chơi thấy phòng đông thì lùi về cửa, quái chui vào từng con, trận thành nhàm [7a]. Nới rộng cửa **không** sửa được [7a]. Cách sửa, nên dùng vài cách cùng lúc:

- Đặt một chỗ đứng tốt ngay bên trong phòng để người chơi muốn tiến vào.
- Đặt thứ đáng giá ở giữa phòng.
- Chia phòng bằng vật che để đứng ở cửa không thấy hết.
- Đóng cửa sau lưng, dùng vừa phải.

**Foxy:** quái đứng sẵn và trận bắt đầu khi bước vào. Đặt vùng kích hoạt **sâu trong phòng ít nhất một cú lăn**, để khi cửa đóng thì
Foxy đã ở trong, không kẹt ở ngưỡng cửa.

### 7.3. Chọn quái

| Số loại quái trong trận | Dùng để |
|---|---|
| 1 | Dạy đòn của loại đó |
| 2 | Tạo thế phối hợp |
| 3 | Trận phức tạp |
| 4 trở lên | Dễ thành hỗn loạn, tránh |

Bảng theo [7], và nhà thiết kế game chặt chém cũng thường dừng ở khoảng 3 loại [11].

- Loại quái mới phải có trận ra mắt riêng, ít con, rộng chỗ [11].
- Trộn theo vai: một con ép lại gần, một con ép phải di chuyển. Đừng trộn hai con cùng vai.
- Hạn chế quái hiện ra sau lưng hoặc ngoài khung hình [12].
- Quái không tự đi vào bẫy, nhìn sẽ ngớ ngẩn. Bẫy là để người chơi đẩy quái vào [13].

### 7.4. Ba câu hỏi cho mỗi trận [7]

1. **Mở đầu:** người chơi có kịp nhìn và chọn lúc bắt đầu không?
2. **Giữa trận:** có gì thay đổi để họ phải đổi cách đánh không?
3. **Kết:** làm sao biết đã xong? Cửa mở, đèn sáng, nhạc đổi?

---

## 8. Câu đố

Theo luật của nhóm: **nhìn là hiểu, làm mới khó**.

1. Vào phòng thấy ngay **đích** và **thứ bấm được**.
2. Lần đầu gặp cơ chế thì không phạt nặng.
3. Làm đúng phải thấy thế giới đổi ngay: đèn chạy, cửa rung, nước rút. Hành động của người chơi nên để lại dấu vết nhìn thấy được [1].
4. Làm sai thì thử lại trong vài giây, không bắt đi bộ lại từ xa.
5. Không nhét câu đố rời vào giữa trận đánh, trừ khi câu đố là một phần của trận [11].
6. Không bao giờ cần vật phẩm phải mua.

---

## 9. Kể chuyện bằng cảnh

Có ba lớp chuyện [1]: chuyện nói thẳng (thoại, cảnh cắt), chuyện nằm trong cảnh (đồ vật, dấu vết), và chuyện người chơi tự tạo ra khi chơi.

**Foxy:**

- Mỗi món trang trí trả lời được câu "ai để nó ở đây, vì sao?". Không trả lời được thì bỏ.
- Một phòng một ý. Ví dụ móc treo tạp dề của người không về, càng lên cao càng nhiều.
- Đặt chi tiết truyện ở chỗ nghỉ, không đặt giữa trận vì không ai nhìn.
- Dấu vết trước, lời giải sau. Người chơi thấy hậu quả rồi mới gặp nguyên nhân.

---

## 10. Ánh sáng

Làm một lượt đèn từ sớm, ngay khi còn khối xám [2a]. Đi theo bốn lượt [2a]:

1. **Tổng thể:** trời, ánh sáng nền.
2. **Dẫn đường:** cửa ra chính sáng nhất, lối phụ mờ hơn.
3. **Lối chơi:** báo trước trận đánh, làm nổi câu đố.
4. **Không khí:** chi tiết cuối cùng, đừng quá tay.

Đèn nên có nguồn nhìn thấy được như lồng đèn, cửa sổ, dung nham [2a].

**Foxy:** renderer là GL Compatibility và có bản web, nên ưu tiên vật liệu phát sáng và quầng giả, hạn chế đèn thật đổ bóng. Đo FPS sau mỗi lượt đèn.

---

## 11. Chơi thử

Bốn kiểu [4]: tự chơi hằng ngày, đồng đội góp ý sau mỗi bước, cho người ngoài chơi, và chơi mù (gần như không hướng dẫn).

**Trong buổi thử** [4]

- Ngồi chếch phía sau, không nhắc, không giải thích. Chỉ can thiệp khi họ kẹt hẳn hoặc map hỏng.
- Ghi lại: thời gian tới từng mốc, số lần chết và chết ở đâu, chỗ đứng lại nhìn quanh, chỗ đi ngược.

**Sau buổi thử** [4]

- Hỏi xem họ **hiểu** gì ("ánh sáng cam nghĩa là gì?") trước khi hỏi họ **thích** gì.
- Lời góp ý là triệu chứng, chưa chắc là cách chữa. "Thêm bản đồ đi" thường nghĩa là "tôi bị lạc ở đây".

| Thấy gì | Thường là do | Thử sửa |
|---|---|---|
| Đứng yên nhìn quanh | Không rõ đích | Tăng một mức dẫn đường (mục 6) |
| Đi qua cửa mà không thấy | Cửa chìm vào nền | Đổi ánh sáng, độ tương phản |
| Đứng ở cửa đánh | Lỗi đứng ở cửa | Mục 7.2 |
| Chết mà không biết vì sao | Bị đánh từ ngoài khung hình, đòn khó đọc | Dời quái, tăng báo trước |
| Bỏ qua phần thưởng | Không thấy hoặc không đáng | Đưa vào tầm nhìn, đổi thưởng |
| Kêu trống vắng | Phòng không có việc để làm | Thêm mục đích, không thêm đồ trang trí |

---

## 12. Mẫu dùng ngay

### 12.1. Phiếu thiết kế phòng

```
Tên phòng / tier:
Cảm xúc muốn có:
Mục đích (trận / câu đố / chìa / thưởng / truyện):
Người chơi học hoặc nhận gì:
Khoá nào, chìa ở đâu:
Lối vào, lối ra, đường tắt:
Kích thước (m) và hướng đi trên màn hình:
Quái: loại, số lượng, chỗ đứng:
Mốc nhận ra phòng:
Độ căng 1-5, phòng trước và sau là mấy:
Chết thì quay lại từ đâu, mất bao lâu:
Câu chưa chốt, cần hỏi:
```

### 12.2. Kiểm nhanh trước khi làm đẹp

- [ ] Đi hết tuyến bằng player thật, không bay trong editor.
- [ ] Người chưa biết map qua được mà không cần nhắc.
- [ ] Thử mọi thứ tự nhặt chìa, không kẹt.
- [ ] Mọi cửa, lối ra, vật bấm được nhìn rõ từ camera game.
- [ ] Không có quái đánh trúng từ ngoài khung hình.
- [ ] Không có 3 đoạn căng liền nhau, không có đoạn đi bộ trống quá 10 giây.
- [ ] Mỗi phòng có mục đích và có một mốc riêng.
- [ ] Tối đa 4 checkpoint mỗi tier.

Xong phần này vẫn phải làm đủ mục 6 của `docs/map_building_rules.md` mới được báo xong.

---

## 13. Nguồn

Đã mở và đọc ngày 29/12/2026. Nội dung ở trên là diễn đạt lại, không chép nguyên văn.

| Số | Nguồn |
|---|---|
| [1] | Dan Taylor, *Ten Principles of Good Level Design*: [phần 1](https://www.gamedeveloper.com/design/ten-principles-of-good-level-design-part-1-), [phần 2](https://gamedeveloper.com/design/ten-principles-of-good-level-design-part-2-) |
| [2] | The Level Design Book: [quy trình](https://book.leveldesignbook.com/process/overview), [mặt bằng](https://book.leveldesignbook.com/process/layout), [khối xám](https://book.leveldesignbook.com/process/blockout), [số đo](https://book.leveldesignbook.com/process/blockout/metrics) |
| [2a] | The Level Design Book: [ánh sáng](https://book.leveldesignbook.com/process/lighting) |
| [3] | The Level Design Book: [nhịp](https://book.leveldesignbook.com/process/preproduction/pacing) |
| [4] | The Level Design Book: [chơi thử](https://book.leveldesignbook.com/process/blockout/playtesting) |
| [5] | Boris the Brave, [Lock and Key Dungeons](https://www.boristhebrave.com/2021/02/27/lock-and-key-dungeons) |
| [6] | The Level Design Book: [dẫn đường](https://book.leveldesignbook.com/process/blockout/wayfinding) |
| [7] | The Level Design Book: [trận đánh](https://book.leveldesignbook.com/process/combat/encounter) |
| [7a] | Andrew Yoder, [The Door Problem of Combat Design](https://gamedeveloper.com/design/the-door-problem-of-combat-design) |
| [8] | MCV/Develop, [Nintendo's level design secrets in four steps](https://www.mcvuk.com/development/video-nintendos-level-design-secrets-in-four-steps) |
| [9] | Wikipedia, [Koichi Hayashida](https://en.wikipedia.org/wiki/Koichi_Hayashida) |
| [10] | Game Informer, [Afterwords: Death's Door](https://www.gameinformer.com/afterwords/2021/09/22/afterwords-deaths-door), phỏng vấn Mark Foster và David Fenn |
| [11] | Bart Vossen, [Level Design for Melee Combat Systems](https://gamedeveloper.com/design/level-design-for-melee-combat-systems) |
| [12] | Pete Ellis, [How an Environment Layout Affects Difficulty](https://80.lv/articles/how-an-environment-layout-affects-difficulty) |
| [13] | Bart Vossen, [Incorporating Level Design in Melee Combat Systems](https://gamedeveloper.com/design/incorporating-level-design-in-melee-combat-systems-) |

**Giới hạn của nguồn:**

- [7a] và [12] viết cho game bắn súng. Ở đây chỉ lấy phần dùng được cho cận chiến.
- [8] và [9] là bài tin và Wikipedia, không phải lời Hayashida trực tiếp. Bài phỏng vấn gốc không mở được.
- Nửa sau của [13] chỉ đọc được qua bản tóm tắt.
- Bài của Unity về cách dựng cảnh Death's Door không mở được (lỗi 404), nên không dùng làm nguồn.
