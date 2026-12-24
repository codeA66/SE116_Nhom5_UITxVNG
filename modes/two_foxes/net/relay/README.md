# Máy chủ trung gian của chế độ hai cáo

Ghép hai máy theo mã phòng rồi chuyển gói qua lại. Không biết luật chơi, không lưu gì.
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
| `/new?v=2` | `{"type":"room","code":"ABCDE"}`, có người vào thì `{"type":"peer_joined"}` |
| `/join/ABCDE?v=2` | `{"type":"joined"}` |

Một bên thoát: bên kia nhận `{"type":"peer_left"}`. Mã đóng: 4001 chủ phòng rời, 4004 không có phòng,
4009 đủ người, 4010 khác bản game. `v` là `NetSession.PROTOCOL`: đổi định dạng gói thì tăng số này.
Máy chủ chỉ chuyển gói, không biết gì về luật chơi: việc bấm Sẵn sàng (gói `READY`) do chủ phòng chốt rồi báo bắt đầu.
