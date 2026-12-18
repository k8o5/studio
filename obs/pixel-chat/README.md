# K8O5 Pixel Chat for OBS

A single-file, transparent OBS browser overlay that turns active Twitch chatters into animated pixel-style 3D characters. It reads chat; it never posts messages. It is not a Twitch Extension.

## Start

1. Download `K8O5-PIXEL-CHAT.html` and add it as a **Browser** source in OBS. Enable **Local file** and set the source to **1920 × 1080**.
2. Right-click the source → **Interact**. Press **O** or choose **SETUP**, type your Twitch channel without `#`, then click **LIVE verbinden**.
3. For an OBS URL with a preselected channel, serve the HTML on your own static host and add `?channel=your_channel` (optionally `&quiet=1`). Use `?demo=1` or **Demo starten** for a test without Twitch.

## Chat commands

- `!character`, `!dance`, `!beta <character>`: change, animate, or suggest a character.
- `!shop`, `!shop legend`, `!shop blades`, `!buy <id>`, `!equip <id>`, `!show`: browse and show accessories. `!shop all` quotes the missing items; `!buy all` confirms.
- `!spin`: cosmetic slot animation with a 60-second cooldown.
- `!coins`, `!bj`, `!deal`, `!hit`, `!stand`: local arcade credits only. Credits cannot be bought, transferred, redeemed, or paid out.

Public chat is read via Twitch IRC over WebSocket. There is no backend, login, API key, or analytics. Balances, inventories, and character suggestions stay in the browser storage of the streamer’s OBS source, not a shared account. A fresh viewer starts with 360 play credits.

MIT. The bundled Three.js license and copyright notice are preserved inside the HTML.
