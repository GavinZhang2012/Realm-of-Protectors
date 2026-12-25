// Realm of Protectors online server: player IDs, friends, custom rooms and match relay.
//
// It keeps nothing on disk (Render's free tier forgets files when it restarts):
//  - A player's UID comes from a secret key their game made once and keeps in user://online.cfg.
//    The server hashes the key, so nobody can use someone else's UID without their key.
//  - Each game keeps its own friend list and sends it when it connects. Friends see each other's
//    online status only when BOTH have the other in their list.
//  - Friend requests to someone offline wait in memory; the game also sends its unanswered
//    requests again every time it connects, so a restart loses nothing.
//
// Matches use lockstep: every game runs the same simulation, so the server only collects the
// players' commands and sends them to everyone in "turns" (one every 50 ms, 3 game ticks each).
// No text chat on purpose: players only see names and UIDs of friends and room-mates.

const http = require("http");
const crypto = require("crypto");
const { WebSocketServer } = require("ws");

const PORT = process.env.PORT || 8080;
const PROTOCOL = 1;            // bump when the messages change; old games are told to update
const TURN_MS = 50;            // one turn = 3 ticks at 60 ticks per second
const READY_TIMEOUT_MS = 60000;
const ROLES = ["vanguard", "arcanist", "stalker", "ranger"];
const CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";   // no I/O/0/1, easy to read out loud
const MAX_FRIENDS = 200;

const players = new Map();     // uid -> {ws, uid, name, friends:Set, room:code|null, platform}
const pendingReq = new Map();  // uid -> Map(fromUid -> name)   friend requests waiting for them
const rooms = new Map();       // code -> room

// ------------------------------------------------------------------ helpers
const uidFromKey = (key) => {
  const h = crypto.createHash("sha256").update("rop-uid:" + key).digest();
  return String(100000000 + (h.readUInt32BE(0) % 900000000));     // 9 digits
};
const cleanName = (n) => {
  n = String(n || "").replace(/[^A-Za-z0-9 _-]/g, "").replace(/\s+/g, " ").trim().slice(0, 16);
  return n.length >= 3 ? n : "Protector";
};
const isUid = (u) => typeof u === "string" && /^\d{9}$/.test(u);
const send = (p, msg) => { if (p && p.ws.readyState === 1) p.ws.send(JSON.stringify(msg)); };
const mutual = (a, b) => a && b && a.friends.has(b.uid) && b.friends.has(a.uid);

function presenceOf(p, viewer) {
  // what `viewer` may see about uid p
  if (!p || !mutual(p, viewer)) return { online: false };
  const r = p.room ? rooms.get(p.room) : null;
  return { online: true, name: p.name, room: r ? r.code : "", in_match: !!(r && r.state === "playing") };
}
function pushPresence(p) {
  // tell p's friends (the mutual ones) that p changed
  for (const f of p.friends) {
    const fp = players.get(f);
    if (fp && mutual(p, fp)) send(fp, { t: "presence", uid: p.uid, ...presenceOf(p, fp) });
  }
}

// ------------------------------------------------------------------ rooms
function newCode() {
  for (;;) {
    let c = "";
    for (let i = 0; i < 5; i++) c += CODE_CHARS[crypto.randomInt(CODE_CHARS.length)];
    if (!rooms.has(c)) return c;
  }
}
function roomView(r) {
  return {
    t: "room", code: r.code, host: r.host, state: r.state, difficulty: r.difficulty,
    slots: r.slots.map((s) => ({ team: s.team, role: s.role, uid: s.uid || "", name: s.uid ? s.name : "",
      pid: s.pid, skin: s.skin, ready: s.ready })),
  };
}
function broadcastRoom(r) {
  const v = roomView(r);
  for (const s of r.slots) if (s.uid) send(players.get(s.uid), v);
}
function humans(r) { return r.slots.filter((s) => s.uid); }

function leaveRoom(p, why) {
  const r = p.room ? rooms.get(p.room) : null;
  p.room = null;
  if (!r) return;
  const i = r.slots.findIndex((s) => s.uid === p.uid);
  if (i >= 0) {
    r.slots[i] = { ...r.slots[i], uid: null, name: "", pid: "", skin: "", ready: false };
    if (r.state === "playing") r.pending.push([i, "left"]);   // their Protector becomes a bot for everyone
  }
  if (humans(r).length === 0) {
    closeRoom(r);
  } else {
    if (r.host === p.uid) r.host = humans(r)[0].uid;
    broadcastRoom(r);
  }
  send(p, { t: "room_left", why: why || "" });
  pushPresence(p);
}
function closeRoom(r) {
  if (r.timer) clearInterval(r.timer);
  if (r.readyTimer) clearTimeout(r.readyTimer);
  rooms.delete(r.code);
}
function joinRoom(p, r) {
  if (r.state !== "lobby") return send(p, { t: "error", msg: "That match has already started." });
  // first free slot, on the team with fewer players
  const counts = [0, 1].map((t) => r.slots.filter((s) => s.team === t && s.uid).length);
  const order = counts[0] <= counts[1] ? [0, 1] : [1, 0];
  let slot = -1;
  for (const t of order) {
    slot = r.slots.findIndex((s) => s.team === t && !s.uid);
    if (slot >= 0) break;
  }
  if (slot < 0) return send(p, { t: "error", msg: "That room is full." });
  if (p.room) leaveRoom(p);
  r.slots[slot] = { ...r.slots[slot], uid: p.uid, name: p.name, pid: "", skin: "", ready: false };
  p.room = r.code;
  broadcastRoom(r);
  pushPresence(p);
}

function startMatch(r, lineup) {
  r.state = "playing";
  r.turn = 0;
  r.pending = [];
  r.hashes = new Map();
  r.desynced = false;
  r.loaded = new Set();
  const seed = crypto.randomInt(1, 2147483647);
  const msg = { t: "match_start", seed, lineup, difficulty: r.difficulty, turn_ms: TURN_MS };
  for (const s of humans(r)) {
    send(players.get(s.uid), msg);
    pushPresence(players.get(s.uid));
  }
  // turns start once every game has built the map (or after a minute, without the slow ones)
  r.readyTimer = setTimeout(() => beginTurns(r), READY_TIMEOUT_MS);
}
function beginTurns(r) {
  if (r.timer || r.state !== "playing") return;
  clearTimeout(r.readyTimer);
  r.timer = setInterval(() => {
    const msg = JSON.stringify({ t: "turn", n: r.turn, c: r.pending });
    r.pending = [];
    r.turn++;
    for (const s of r.slots) {
      const p = s.uid && players.get(s.uid);
      if (p && p.ws.readyState === 1) p.ws.send(msg);
    }
  }, TURN_MS);
}
function endMatch(r) {
  if (r.timer) clearInterval(r.timer);
  if (r.readyTimer) clearTimeout(r.readyTimer);
  r.timer = null;
  r.state = "lobby";
  for (const s of r.slots) s.ready = false;
  broadcastRoom(r);
  for (const s of humans(r)) pushPresence(players.get(s.uid));
}

// ------------------------------------------------------------------ messages
function onMessage(ws, state, m) {
  if (m.t === "hello") {
    if (m.protocol !== PROTOCOL) return send({ ws }, { t: "error", fatal: true, msg: "Please update the game to play online." });
    if (typeof m.key !== "string" || m.key.length < 16) return ws.close();
    const uid = uidFromKey(m.key);
    const old = players.get(uid);
    if (old) { old.replaced = true; old.ws.close(4000, "Signed in somewhere else"); if (old.room) leaveRoom(old); }
    const p = { ws, uid, name: cleanName(m.name), friends: new Set(), room: null, platform: String(m.platform || "") };
    players.set(uid, p);
    state.p = p;
    send(p, { t: "welcome", uid, name: p.name, protocol: PROTOCOL });
    const waiting = pendingReq.get(uid);
    if (waiting) for (const [from, name] of waiting) send(p, { t: "friend_req", from, name });
    return;
  }
  const p = state.p;
  if (!p) return;
  const r = p.room ? rooms.get(p.room) : null;
  switch (m.t) {
    case "name":
      p.name = cleanName(m.name);
      if (r) { const s = r.slots.find((x) => x.uid === p.uid); if (s) s.name = p.name; broadcastRoom(r); }
      pushPresence(p);
      break;
    case "friends": {   // the game's whole friend list (sent on connect and after changes)
      const list = (Array.isArray(m.list) ? m.list : []).filter(isUid).slice(0, MAX_FRIENDS);
      const before = p.friends;
      p.friends = new Set(list);
      for (const u of list) send(p, { t: "presence", uid: u, ...presenceOf(players.get(u), p) });
      // people who just became (or stopped being) mutual friends hear about it
      for (const u of new Set([...before, ...list])) {
        const fp = players.get(u);
        if (fp) send(fp, { t: "presence", uid: p.uid, ...presenceOf(p, fp) });
      }
      break;
    }
    case "friend_req": {
      if (!isUid(m.to) || m.to === p.uid) return send(p, { t: "error", msg: "That isn't a valid UID." });
      const to = players.get(m.to);
      if (to) send(to, { t: "friend_req", from: p.uid, name: p.name });
      else {
        if (!pendingReq.has(m.to)) pendingReq.set(m.to, new Map());
        const box = pendingReq.get(m.to);
        if (box.size < 50) box.set(p.uid, p.name);
      }
      break;
    }
    case "friend_ok":       // accepted a request: both games add each other
    case "friend_no":
    case "friend_rm": {
      if (!isUid(m.to)) return;
      const box = pendingReq.get(p.uid);
      if (box) { box.delete(m.to); if (!box.size) pendingReq.delete(p.uid); }
      if (m.t !== "friend_no") send(players.get(m.to), { t: m.t, from: p.uid, name: p.name });
      break;
    }
    case "invite": {
      const to = players.get(m.to);
      if (!r || !to || !mutual(p, to)) return send(p, { t: "error", msg: "You can only invite online friends." });
      send(to, { t: "invite", from: p.uid, name: p.name, code: r.code });
      break;
    }
    case "room_create": {
      if (p.room) leaveRoom(p);
      const code = newCode();
      const slots = [];
      for (const team of [0, 1]) for (const role of ROLES) slots.push({ team, role, uid: null, name: "", pid: "", skin: "", ready: false });
      const room = { code, host: p.uid, state: "lobby", difficulty: 1, slots };
      rooms.set(code, room);
      joinRoom(p, room);
      break;
    }
    case "room_join": {
      const room = rooms.get(String(m.code || "").toUpperCase().trim());
      if (!room) return send(p, { t: "error", msg: "No room with that code." });
      joinRoom(p, room);
      break;
    }
    case "room_leave":
      leaveRoom(p);
      break;
    case "room_slot": {     // move to an empty slot (another team or role)
      if (!r || r.state !== "lobby") return;
      const i = r.slots.findIndex((s) => s.uid === p.uid);
      const j = m.slot | 0;
      if (i < 0 || j < 0 || j >= r.slots.length || r.slots[j].uid) return;
      r.slots[j] = { ...r.slots[j], uid: p.uid, name: p.name, pid: "", skin: "", ready: false };
      r.slots[i] = { ...r.slots[i], uid: null, name: "", pid: "", skin: "", ready: false };
      broadcastRoom(r);
      break;
    }
    case "room_pick": {     // choose a Protector (+ skin, spells, build) for your slot
      if (!r || r.state !== "lobby") return;
      const s = r.slots.find((x) => x.uid === p.uid);
      if (!s) return;
      s.pid = String(m.pid || "").slice(0, 24);
      s.skin = String(m.skin || "").slice(0, 32);
      s.spells = Array.isArray(m.spells) ? m.spells.slice(0, 2).map(String) : [];
      s.build = Array.isArray(m.build) ? m.build.slice(0, 12).map(String) : [];
      s.auto_level = !!m.auto_level;
      s.ready = !!s.pid;
      broadcastRoom(r);
      break;
    }
    case "room_difficulty":
      if (!r || r.host !== p.uid || r.state !== "lobby") return;
      r.difficulty = Math.max(0, Math.min(2, m.difficulty | 0));
      broadcastRoom(r);
      break;
    case "room_kick": {
      if (!r || r.host !== p.uid || r.state !== "lobby") return;
      const s = r.slots[m.slot | 0];
      if (s && s.uid && s.uid !== p.uid) leaveRoom(players.get(s.uid), "The host removed you from the room.");
      break;
    }
    case "room_start": {
      if (!r || r.host !== p.uid || r.state !== "lobby") return;
      if (humans(r).some((s) => !s.ready)) return send(p, { t: "error", msg: "Everyone has to pick a Protector first." });
      // the host's game picked the bots; humans keep exactly what they chose
      const lineup = (Array.isArray(m.bots) ? m.bots : []).slice(0, 8);
      const out = r.slots.map((s, i) => s.uid
        ? { team: s.team, role: s.role, pid: s.pid, skin: s.skin, uid: s.uid, name: s.name,
            spells: s.spells || [], build: s.build || [], auto_level: !!s.auto_level }
        : { team: s.team, role: s.role, pid: String((lineup[i] || {}).pid || ""), skin: String((lineup[i] || {}).skin || ""), uid: "" });
      if (out.some((e) => !e.pid)) return send(p, { t: "error", msg: "Couldn't pick the bots, try again." });
      startMatch(r, out);
      break;
    }
    case "loaded":
      if (!r || r.state !== "playing") return;
      r.loaded.add(p.uid);
      if (humans(r).every((s) => r.loaded.has(s.uid))) beginTurns(r);
      break;
    case "cmd": {           // a command for this turn: [slot, ...command]
      if (!r || r.state !== "playing" || !Array.isArray(m.c)) return;
      const i = r.slots.findIndex((s) => s.uid === p.uid);
      if (i >= 0 && r.pending.length < 400) r.pending.push([i, ...m.c.slice(0, 6)]);
      break;
    }
    case "hash": {          // every game reports a checksum now and then; they must all match
      if (!r || r.state !== "playing" || r.desynced) return;
      const n = m.n | 0;
      if (!r.hashes.has(n)) r.hashes.set(n, m.v);
      else if (r.hashes.get(n) !== m.v) {
        r.desynced = true;
        for (const s of humans(r)) send(players.get(s.uid), { t: "desync", n });
      }
      if (r.hashes.size > 50) r.hashes.delete(r.hashes.keys().next().value);
      break;
    }
    case "match_end":
      if (r && r.state === "playing") endMatch(r);
      break;
    case "ping":
      send(p, { t: "pong", c: m.c });
      break;
  }
}

// ------------------------------------------------------------------ server
const server = http.createServer((req, res) => {
  // Render checks this to see the server is up (and it shows a friendly page in a browser)
  res.writeHead(200, { "Content-Type": "text/plain" });
  res.end(`Realm of Protectors server - ${players.size} online, ${rooms.size} rooms\n`);
});
const wss = new WebSocketServer({ server, maxPayload: 64 * 1024 });
wss.on("connection", (ws) => {
  const state = { p: null };
  ws.isAlive = true;
  ws.on("pong", () => (ws.isAlive = true));
  ws.on("message", (data) => {
    let m;
    try { m = JSON.parse(data); } catch { return; }
    if (m && typeof m.t === "string") {
      try { onMessage(ws, state, m); } catch (e) { console.error("message error", e); }
    }
  });
  ws.on("close", () => {
    const p = state.p;
    if (!p || p.replaced) return;
    if (p.room) leaveRoom(p);
    players.delete(p.uid);
    for (const f of p.friends) {
      const fp = players.get(f);
      if (fp && fp.friends.has(p.uid)) send(fp, { t: "presence", uid: p.uid, online: false });
    }
  });
});
// drop connections that stopped answering (closed laptop, lost Wi-Fi)
setInterval(() => {
  for (const ws of wss.clients) {
    if (!ws.isAlive) { ws.terminate(); continue; }
    ws.isAlive = false;
    ws.ping();
  }
}, 20000);

server.listen(PORT, () => console.log(`Realm of Protectors server on port ${PORT}`));
