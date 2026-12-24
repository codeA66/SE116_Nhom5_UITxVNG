# Máy chủ trung gian của các chế độ chơi chung

Ghép 2 tới 4 máy theo mã phòng rồi chuyển gói cho những người còn lại. Không biết luật chơi, không lưu gì.
Thư mục này không vào bản xuất game (`.gdignore`). `node_modules/` không vào git.

## Chạy thử trên một máy

Cần Node.js. Lần đầu trên máy mới: `npm install --save-dev wrangler`.

```
npx wrangler dev
```

Thấy dòng `Ready on http://127.0.0.1:8787` là xong. Đổi `relay_url` của node `Session` thành `ws://127.0.0.1:8787`
(nhớ trả lại trước khi commit). Mở `net/session/two_foxes_online.tscn` trong Godot,
bật Debug > Customize Run Instances cho chạy 2 cửa sổ, rồi bấm F6.

Muốn giả lập mạng xa: node `Session/LaggyChannel`, sửa `delay_ms` (trễ một chiều; đi về gấp đôi) và `jitter_ms`.

## Đưa lên mạng

Cần tài khoản Cloudflare (gói miễn phí là đủ để thử).

```
npx wrangler login
npx wrangler deploy
```

Bản đang chạy: `https://foxy-relay.foxy-coop.workers.dev`. Đổi tài khoản thì ghi địa chỉ mới vào `relay_url` của node
`Session`, nhớ đổi `https` thành `wss`.

## Giao thức

| Đường dẫn | Nhận về |
|---|---|
| `/new?v=5&max=4` | `{"type":"room","code":"ABCDE"}`, có người vào thì `{"type":"peer_joined","slot":1}` |
| `/join/ABCDE?v=5` | `{"type":"joined","slot":1,"peers":[0]}` |

Mỗi người giữ một chỗ (`slot`), chủ phòng là 0. Byte đầu của mọi tin nhị phân là chỗ của người gửi, máy chủ tự ghi.
Bản game cũ (v3 trở xuống) không gửi `max`: phòng hai người, tin được chuyển nguyên từng byte như trước.

Chủ phòng gửi `{"type":"lock","on":true}` lúc bắt đầu đánh để không ai vào giữa trận, `false` lúc xong trận.

Một người thoát: những người khác nhận `{"type":"peer_left","slot":1}`; chủ phòng thoát thì cả phòng đóng.
Mã đóng: 4001 chủ phòng rời, 4004 không có phòng, 4009 đủ người, 4010 khác bản game, 4011 đang đánh dở. `v` là `NetSession.PROTOCOL`: đổi định dạng gói thì tăng số này.
Máy chủ chỉ chuyển gói, không biết gì về luật chơi: việc bấm Sẵn sàng (gói `READY`) do chủ phòng chốt rồi báo bắt đầu.

## Gói của game

Máy chủ không đọc phần này, chỉ các máy chơi hiểu với nhau. Mọi gói của một khung hình được `NetSession` gộp thành một tin
(1 byte chỗ người gửi, rồi 2 byte độ dài + gói, nối tiếp nhau) vì gói miễn phí của Cloudflare tính theo số tin.

| Gói | Ai gửi | Việc |
|---|---|---|
| `FOX` | mọi máy | con cáo của máy đó |
| `ROOM` | chủ phòng, NEXT thì cả hai | mở màn nào, từ phòng nào |
| `READY` | cả hai | phòng chờ |
| `COURSE` | chủ phòng, SOLVED và TALLY thì cả hai | qua phòng, hồi sinh, về đích, sổ ghi tội |
| `PIECE` | chủ phòng | trạng thái đều nhịp của các món trong phòng đang chơi |
| `PIECE_EVENT` | cả hai | việc xảy ra một lần: ngã, vỡ, sụp, ném |

Món đồ mới cần đồng bộ: thêm một lớp con của `PieceAdapter` trong `net/sync/pieces/` và một dòng trong `PieceSync.ADAPTERS`.
Trúng đòn hay không thì máy của con cáo đó tự xét (`TwoFox.is_local`).
