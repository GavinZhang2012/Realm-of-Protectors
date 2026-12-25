# Realm of Protectors online server

The small server behind **Play Online**: player UIDs, friends, custom rooms, and the match relay.
It is one Node.js file (`server.js`) and keeps nothing on disk, so it runs fine on a free host.

## Put it online with Render (free)
1. Make an account at [render.com](https://render.com) (sign in with GitHub is easiest).
2. **New > Blueprint**, pick the `Realm-of-Protectors` repository. Render reads `render.yaml` and creates a
   web service called `realm-of-protectors` from the `server/` folder.
3. When it says **Live**, open its address (for example `https://realm-of-protectors.onrender.com`).
   You should see `Realm of Protectors server - 0 online, 0 rooms`.
4. The game connects to `wss://realm-of-protectors.onrender.com` by default
   (`scripts/net/net.gd`, `DEFAULT_SERVER`). If Render gave your service a different address, change
   that line, or type the address in the game's Online screen (**Server** box at the bottom, then **Use**).

Every push to GitHub redeploys the server. The free plan sleeps after 15 minutes with nobody online;
the first player to connect wakes it up, which takes about 30 seconds (the game keeps retrying).

## Run it on your own PC
```
cd server
npm install
npm start
```
Then in the game's Online screen set the server to `ws://localhost:8080`.
Two copies of the game on one PC need different identities: start the second with `--net-profile=b`.

## How it works
- **UID:** the game makes a secret key once (`user://online.cfg`). The server hashes it into a 9-digit
  UID, so nobody can use your UID without that file. If the file is deleted you get a new UID.
- **Friends:** each game keeps its own friend list and sends it when it connects. You see a friend
  online only when you are on each other's lists. Requests to someone offline wait on the server, and
  the game sends unanswered requests again each time it connects.
- **Rooms:** 8 slots (4 roles per team). People pick a slot and a Protector; the host picks the bot
  level and starts. Empty slots become bots, picked by the host's game.
- **Matches (lockstep):** every game runs the same simulation from the same seed. The server only
  collects the players' orders (move, attack, cast, buy...) and sends them to everyone in turns, one
  every 50 ms. Every 5 s the games send a checksum; if they ever differ the players are told the match
  went out of sync. A player who leaves is replaced by a bot.
- **Safety:** there is no chat. Other players only see your name (3-16 letters and numbers) and UID.

## Testing two games against each other
```
cd server && npm start
godot --headless --path . -- --server=ws://127.0.0.1:8080 --net-profile=a --nettest=host --nettest-file=code.txt --mute
godot --headless --path . -- --server=ws://127.0.0.1:8080 --net-profile=b --nettest=join --nettest-file=code.txt --mute
```
Both print `[nettest] turn N hash ...` every 5 s; the lines must be the same in both.
