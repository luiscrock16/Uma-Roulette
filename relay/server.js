const http = require("http");
const { WebSocketServer } = require("ws");

const PORT = parseInt(process.env.PORT || "8080", 10);
const CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

// rooms: Map<code, { host: WebSocket, peers: Map<number, WebSocket>, nextId: number }>
const rooms = new Map();

function generateCode() {
  for (let attempt = 0; attempt < 100; attempt++) {
    let code = "";
    for (let i = 0; i < 5; i++) {
      code += CHARS[Math.floor(Math.random() * CHARS.length)];
    }
    if (!rooms.has(code)) return code;
  }
  return String(Date.now()).slice(-5);
}

function sendJson(ws, obj) {
  if (ws && ws.readyState === 1) {
    ws.send(JSON.stringify(obj));
  }
}

const server = http.createServer((req, res) => {
  res.writeHead(200, { "Content-Type": "text/plain" });
  res.end(`Uma-Roulette Relay OK | Active rooms: ${rooms.size}\n`);
});

const wss = new WebSocketServer({ server });

wss.on("connection", (ws) => {
  ws.roomCode = null;
  ws.peerId = 0;

  ws.on("message", (data, isBinary) => {
    if (!isBinary) {
      let msg;
      try {
        msg = JSON.parse(data.toString("utf8"));
      } catch {
        return;
      }

      if (msg.cmd === "create") {
        const code = generateCode();
        const room = { host: ws, peers: new Map([[1, ws]]), nextId: 2 };
        rooms.set(code, room);
        ws.roomCode = code;
        ws.peerId = 1;
        sendJson(ws, { cmd: "created", code, peer_id: 1 });
        return;
      }

      if (msg.cmd === "join") {
        const code = String(msg.code || "").trim().toUpperCase();
        const room = rooms.get(code);
        if (!room) {
          sendJson(ws, { cmd: "error", msg: `Sala '${code}' no encontrada` });
          return;
        }
        if (room.peers.size >= 8) {
          sendJson(ws, { cmd: "error", msg: "La sala esta llena" });
          return;
        }
        const pid = room.nextId++;
        room.peers.set(pid, ws);
        ws.roomCode = code;
        ws.peerId = pid;
        sendJson(ws, { cmd: "joined", code, peer_id: pid });
        for (const [otherId, otherWs] of room.peers.entries()) {
          if (otherId !== pid) {
            sendJson(otherWs, { cmd: "peer_connected", peer_id: pid });
          }
          if (otherId !== pid && otherId !== 1) {
            sendJson(ws, { cmd: "peer_connected", peer_id: otherId });
          }
        }
        return;
      }
      return;
    }

    // Binary packet relay: [target_peer_id: int32 LE (4B)][godot_payload...]
    const buf = Buffer.isBuffer(data) ? data : Buffer.from(data);
    if (buf.length < 4 || !ws.roomCode) return;
    const room = rooms.get(ws.roomCode);
    if (!room) return;

    const targetId = buf.readInt32LE(0);
    const payload = buf.subarray(4);
    const out = Buffer.allocUnsafe(4 + payload.length);
    out.writeInt32LE(ws.peerId, 0);
    payload.copy(out, 4);

    if (targetId === 0) {
      for (const [pid, peerWs] of room.peers.entries()) {
        if (pid !== ws.peerId && peerWs.readyState === 1) {
          peerWs.send(out);
        }
      }
    } else if (targetId > 0) {
      const dest = room.peers.get(targetId);
      if (dest && dest.readyState === 1) {
        dest.send(out);
      }
    } else {
      const excludeId = -targetId;
      for (const [pid, peerWs] of room.peers.entries()) {
        if (pid !== ws.peerId && pid !== excludeId && peerWs.readyState === 1) {
          peerWs.send(out);
        }
      }
    }
  });

  ws.on("close", () => {
    if (!ws.roomCode) return;
    const room = rooms.get(ws.roomCode);
    if (!room) return;
    const pid = ws.peerId;
    room.peers.delete(pid);
    if (pid === 1) {
      for (const [, otherWs] of room.peers.entries()) {
        sendJson(otherWs, { cmd: "host_disconnected" });
        otherWs.close();
      }
      rooms.delete(ws.roomCode);
    } else {
      for (const [, otherWs] of room.peers.entries()) {
        sendJson(otherWs, { cmd: "peer_disconnected", peer_id: pid });
      }
      if (room.peers.size === 0) {
        rooms.delete(ws.roomCode);
      }
    }
  });
});

server.listen(PORT, () => {
  console.log(`Uma-Roulette WebSocket Relay listening on port ${PORT}`);
});
