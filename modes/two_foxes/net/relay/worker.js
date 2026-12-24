// Máy chủ trung gian: ghép hai máy theo mã phòng rồi chuyển gói nguyên vẹn qua lại. Không biết luật chơi.
//   /new?v=1         tạo phòng, nhận {"type":"room","code":"ABCDE"}
//   /join/ABCDE?v=1  vào phòng, nhận {"type":"joined"}, chủ phòng nhận {"type":"peer_joined"}
import { DurableObject } from "cloudflare:workers";

// Bỏ các chữ dễ đọc nhầm (I, L, O)
const LETTERS = "ABCDEFGHJKMNPQRSTUVWXYZ";
const CODE_LENGTH = 5;
const CREATE_TRIES = 5;
const MAX_MESSAGE_BYTES = 1024;
// Trình duyệt không cho đọc lỗi HTTP lúc mở WebSocket: nhận kết nối rồi đóng kèm mã riêng
const CLOSE = { NO_ROOM: 4004, FULL: 4009, VERSION: 4010, HOST_LEFT: 4001 };

function makeCode() {
  const bytes = crypto.getRandomValues(new Uint8Array(CODE_LENGTH));
  return Array.from(bytes, (b) => LETTERS[b % LETTERS.length]).join("");
}

export default {
  async fetch(request, env) {
    if (request.headers.get("Upgrade") !== "websocket") {
      return new Response("Foxy relay", { status: 200 });
    }
    const url = new URL(request.url);
    const parts = url.pathname.split("/").filter(Boolean);
    const open = (code, role) => {
      const target = new URL(url);
      target.pathname = `/${role}/${code}`;
      const id = env.ROOMS.idFromName(code);
      return env.ROOMS.get(id, { locationHint: "apac-se" }).fetch(new Request(target, request));
    };
    if (parts[0] === "new") {
      for (let i = 0; i < CREATE_TRIES; i++) {
        const response = await open(makeCode(), "host");
        // 409 = mã đang có người dùng, bốc mã khác
        if (response.status !== 409) return response;
      }
      return new Response("Hết mã trống", { status: 503 });
    }
    if (parts[0] === "join" && /^[A-Z]{5}$/.test(parts[1] ?? "")) {
      return open(parts[1], "guest");
    }
    return new Response("Sai địa chỉ", { status: 404 });
  },
};

export class Room extends DurableObject {
  async fetch(request) {
    const url = new URL(request.url);
    const [role, code] = url.pathname.split("/").filter(Boolean);
    const version = url.searchParams.get("v") ?? "";
    const host = this.find("host");
    if (role === "host" && host) return new Response("Trùng mã", { status: 409 });

    const { 0: client, 1: server } = new WebSocketPair();
    const refusal = role === "guest" ? this.refuseGuest(host, version) : null;
    if (refusal) {
      server.accept();
      server.close(refusal[0], refusal[1]);
      return new Response(null, { status: 101, webSocket: client });
    }
    // Nhận kiểu ngủ được: phòng không có gói nào qua lại thì không bị tính thời gian chạy
    this.ctx.acceptWebSocket(server, [role]);
    server.serializeAttachment({ version });
    if (role === "host") {
      server.send(JSON.stringify({ type: "room", code }));
    } else {
      server.send(JSON.stringify({ type: "joined" }));
      host.send(JSON.stringify({ type: "peer_joined" }));
    }
    return new Response(null, { status: 101, webSocket: client });
  }

  refuseGuest(host, version) {
    if (!host) return [CLOSE.NO_ROOM, "no_room"];
    if (this.find("guest")) return [CLOSE.FULL, "full"];
    if (host.deserializeAttachment().version !== version) return [CLOSE.VERSION, "version"];
    return null;
  }

  // Socket đang đóng dở vẫn còn trong danh sách: chỉ lấy cái đang mở
  find(role) {
    return this.ctx.getWebSockets(role).find((ws) => ws.readyState === WebSocket.OPEN);
  }

  other(ws) {
    return this.find(this.ctx.getTags(ws).includes("host") ? "guest" : "host");
  }

  webSocketMessage(ws, message) {
    const size = typeof message === "string" ? message.length : message.byteLength;
    if (size > MAX_MESSAGE_BYTES) return;
    this.other(ws)?.send(message);
  }

  webSocketClose(ws) {
    this.leave(ws);
    try { ws.close(1000); } catch { /* đã đóng rồi */ }
  }

  webSocketError(ws) {
    this.leave(ws);
  }

  // Báo bằng gói chữ chứ không chỉ đóng socket: đóng kiểu ngủ được có lúc không tới được máy bên kia
  leave(ws) {
    const peer = this.other(ws);
    if (!peer) return;
    peer.send(JSON.stringify({ type: "peer_left" }));
    if (this.ctx.getTags(ws).includes("host")) peer.close(CLOSE.HOST_LEFT, "host_left");
  }
}
