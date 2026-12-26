// Máy chủ trung gian: ghép các máy theo mã phòng rồi chuyển gói cho những người còn lại. Không biết luật chơi.
//   /new?v=5&max=4   tạo phòng, nhận {"type":"room","code":"ABCDE"}
//   /join/ABCDE?v=5  vào phòng, nhận {"type":"joined","slot":2,"peers":[0,1]}, người cũ nhận {"type":"peer_joined","slot":2}
// Chủ phòng là chỗ 0. Byte đầu mỗi gói nhị phân là chỗ của người gửi, do máy chủ ghi.
// Bản game cũ không gửi max: phòng hai người, gói giữ nguyên từng byte.
import { DurableObject } from "cloudflare:workers";

// Bỏ các chữ dễ đọc nhầm (I, L, O)
const LETTERS = "ABCDEFGHJKMNPQRSTUVWXYZ";
const CODE_LENGTH = 5;
const CREATE_TRIES = 5;
const MAX_MESSAGE_BYTES = 1024;
const MAX_PLAYERS = 4;
// Trình duyệt không cho đọc lỗi HTTP lúc mở WebSocket: nhận kết nối rồi đóng kèm mã riêng
const CLOSE = { NO_ROOM: 4004, FULL: 4009, VERSION: 4010, HOST_LEFT: 4001, PLAYING: 4011 };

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
    if (role === "host") {
      const asked = url.searchParams.get("max");
      const max = Math.min(Math.max(Number.parseInt(asked, 10) || 2, 2), MAX_PLAYERS);
      this.ctx.acceptWebSocket(server, [role]);
      server.serializeAttachment({ version, slot: 0, max, tagged: asked !== null, locked: false });
      server.send(JSON.stringify({ type: "room", code }));
    } else {
      const others = this.members();
      const slot = this.freeSlot(host);
      this.ctx.acceptWebSocket(server, [role]);
      server.serializeAttachment({ version, slot });
      server.send(JSON.stringify({ type: "joined", slot, peers: others.map((ws) => this.slotOf(ws)) }));
      this.tell(others, { type: "peer_joined", slot });
    }
    return new Response(null, { status: 101, webSocket: client });
  }

  refuseGuest(host, version) {
    if (!host) return [CLOSE.NO_ROOM, "no_room"];
    const room = host.deserializeAttachment();
    if (room.version !== version) return [CLOSE.VERSION, "version"];
    if (this.freeSlot(host) < 0) return [CLOSE.FULL, "full"];
    if (room.locked) return [CLOSE.PLAYING, "playing"];
    return null;
  }

  freeSlot(host) {
    const taken = this.members().map((ws) => this.slotOf(ws));
    const max = host.deserializeAttachment().max ?? 2;
    for (let slot = 1; slot < max; slot++) if (!taken.includes(slot)) return slot;
    return -1;
  }

  // Socket đang đóng dở vẫn còn trong danh sách: chỉ lấy cái đang mở
  members(role) {
    return this.ctx.getWebSockets(role).filter((ws) => ws.readyState === WebSocket.OPEN);
  }

  find(role) {
    return this.members(role)[0];
  }

  // Phòng mở từ trước lần cập nhật máy chủ thì chưa ghi chỗ
  slotOf(ws) {
    return ws.deserializeAttachment()?.slot ?? (this.isHost(ws) ? 0 : 1);
  }

  isHost(ws) {
    return this.ctx.getTags(ws).includes("host");
  }

  others(ws) {
    return this.members().filter((other) => other !== ws);
  }

  // Một máy đang đứt dở không được làm những máy còn lại mất tin
  sendAll(sockets, message) {
    for (const ws of sockets) {
      try { ws.send(message); } catch { /* webSocketClose của máy đó lo tiếp */ }
    }
  }

  tell(sockets, body) {
    this.sendAll(sockets, JSON.stringify(body));
  }

  webSocketMessage(ws, message) {
    const size = typeof message === "string" ? message.length : message.byteLength;
    if (size > MAX_MESSAGE_BYTES) return;
    const room = this.find("host")?.deserializeAttachment();
    if (room?.tagged) {
      if (typeof message === "string") return this.command(ws, message);
      if (size === 0) return;
      new Uint8Array(message)[0] = this.slotOf(ws);
    }
    this.sendAll(this.others(ws), message);
  }

  // {"type":"lock","on":true}: đang đánh thì không nhận thêm người. Chỉ chủ phòng ra lệnh được
  command(ws, text) {
    let body = null;
    try { body = JSON.parse(text); } catch { return; }
    if (body?.type !== "lock" || !this.isHost(ws)) return;
    ws.serializeAttachment({ ...ws.deserializeAttachment(), locked: body.on === true });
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
    const others = this.others(ws);
    this.tell(others, { type: "peer_left", slot: this.slotOf(ws) });
    if (!this.isHost(ws)) return;
    for (const other of others) other.close(CLOSE.HOST_LEFT, "host_left");
  }
}
