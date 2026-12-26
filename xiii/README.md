# Pelican / Pterodactyl XIII dedicated server

This egg runs the classic **XIII (2003)** dedicated server (`System/UCC.exe server`) under Wine. XIII has no native Linux server and is not available through SteamCMD, so the image does **not** ship game files. The 2020 remake is not supported.

## Quick start

1. Install the **GOG release of classic XIII (2003)**, then apply the **XIII All-In-One Installer** (`XIII Windows 10 Edition Setup.exe`, patch 1.4.2.1 / XIII+). Download it from [ModDB](https://www.moddb.com/games/xiii/downloads/xiii-all-in-one-installer); more instructions are on [Opaquit's XIII Files](https://xiii.opaquit.com/2026b.php). During setup, keep **"XIII+ (Multiplayer Patch)"** checked.
2. Check that `System/IpDrvPlus.u` is present in your game folder (about 92 KB, dated February 2018). The all-in-one installer installs it. It contains the community multiplayer update, including the files needed for the InsideXIII server list and for changing the default query port. If it is missing, run the installer again and make sure **XIII+ (Multiplayer Patch)** is selected.
3. Keep only the server files in the game folder and zip their contents directly - do not put the outer `XIII/` folder at the start of the zip:

   ```text
   xiii_server.zip
   ├── Maps/
   ├── Skins/
   ├── Sounds/
   ├── StaticMeshes/
   ├── system/          # may also be System/
   │   ├── Engine.dll
   │   ├── IpDrvPlus.u
   │   ├── MapList.ini
   │   ├── UCC.exe
   │   ├── XIII.ini
   │   └── ...
   └── Textures/
   ```

   Make sure `IpDrvPlus.u` is included in the zip. Remove `Cache/`, `Help/`, `Logs/`, `Save/`, `Video/`, all GOG files and shortcuts, `webcache.zip`, and `XIII Windows 10 Edition Setup.exe`. For example:

   ```bash
   cd GOG\ Games/XIII
   zip -r ~/xiii_server.zip Maps Skins Sounds StaticMeshes system Textures
   ```

4. Host the zip at a direct-download URL and set `DOWNLOAD_URL` to that URL before installing/reinstalling the egg.
5. Allocate **two UDP ports** in the panel: your game port (for example `7777`) and the query port (by default game port + 1, so `7778`). The query port is set by the `QUERY_PORT` variable in the Startup tab, which defaults to `7778`. UDP `8777` is only needed for LAN discovery.
6. Set the desired variables and start the server. On every start the entrypoint automatically overwrites `System/Server.ini` from `System/XIII.ini` and applies your ports and egg settings. With the defaults, a successful start logs `UdpServerQueryPlus(crt): Port 7778 successfully bound.` and `Game engine initialized`. Use `LAN_MODE=false` for InsideXIII online mode (`?GS=1`); `LAN_MODE=true` is for LAN/direct-IP play.
7. On the client, start XIII (same patch/version), press **F2**, and run `SWITCHLEVEL <server-ip>` (use `<server-ip>:<port>` if the game port is not `7777`). The server can also be joined through its IP or the InsideXIII server list when online mode is configured.

Reinstalling downloads and extracts the archive again; existing `System/Server.ini` and other files not present in the archive are kept.

## Ports

The **game port** is the port players connect to. The **query port** is a separate UDP port that the server browser and server-list tools use to check whether the server is online. By default the query port is the game port + 1 (for example, game port `7777` uses query port `7778`).

| Port | Protocol | Purpose |
| --- | --- | --- |
| `SERVER_PORT` (e.g. `7777`) | UDP | Game port from the panel allocation. Passed to the server with `-port=`. |
| `QUERY_PORT` (default `7778`) | UDP | Server query/listing port. Defaults to `7778` (game port `7777` + 1). Can be changed in the panel's Startup tab; allocate this UDP port as well. |
| `8777` | UDP | LAN browser beacon. Needed for LAN discovery/broadcast. Avoid using `8777` as a game or query port. |

Allocate both the game port and `QUERY_PORT` as UDP in the panel. If your panel gives the server a different game port, also set `QUERY_PORT` to game port + 1 (or another free UDP port). If you want LAN broadcast discovery, the container needs a LAN-reachable address (for example host networking); direct-IP joining works with port mappings.

### Running multiple servers on one IP

The egg automatically configures the server to use a separate query port, so multiple servers can run on the same IP as long as each has its own game port and query port. Give each server a different game port and a non-overlapping query port in the panel. For example:

- Server 1: game `7777`, query `7778`
- Server 2: game `7779`, query `7780`

Do not use another server's query port as a game port. The entrypoint switches the server from the stock hardcoded query actor to `IpDrvPlus.UdpServerQueryPlus`, sets its `BindingPort` to `QUERY_PORT`, and reports that port to the InsideXIII master server via `?QPort=` in online mode.

## Startup

The default startup command in the egg builds the same map URL as XIII's own `ServerLauncher.exe`:

```bash
cd System && exec wine UCC.exe server "${XIII_MAP_FILE}?GameIdx=${XIII_GAME_INDEX}?MapName=${XIII_MAP_NAME}?NP={{MAX_PLAYERS}}?FF=${XIII_FRIENDLY_FIRE}?FR={{FRAG_LIMIT}}?TI={{TIME_LIMIT}}?Game=${XIII_GAME_CLASS}?SN=${XIII_SERVER_NAME}?Mutator=${XIII_MUTATOR}?QPort=${XIII_QUERY_PORT}?IsPrivate=${XIII_IS_PRIVATE}${XIII_MODE_OPTION}" -port=${XIII_GAME_PORT} ini=Server.ini log=server.log
```

The entrypoint prepares the `XIII_*` helper variables from the panel variables, for example mapping `GAME_TYPE=ctf` to `GameIdx=2` and `Game=XIIIMP.XIIIMPCTFGameInfo`. Spaces and `?` in server/map names are replaced with `_` to keep the Unreal map URL valid. It also validates the game and query ports and exports `XIII_GAME_PORT` and `XIII_QUERY_PORT`; if `QUERY_PORT` is not set, it falls back to game port + 1. `XIII_IS_PRIVATE` is `Y` only when `SERVER_PASSWORD` is set, otherwise `N`.

With the default game port `7777` and query port `7778`, a successful start logs `UdpServerQueryPlus(crt): Port 7778 successfully bound.` and `Game engine initialized`.

## Variables

| Variable | Default | Description |
| --- | --- | --- |
| `DOWNLOAD_URL` | example URL | Hidden `DOWNLOAD_URL` for the server archive. |
| `SERVER_NAME` | `XIII_Server` | Name shown in the server browser. Only letters, numbers, `_`, `-`, and `.` are allowed. |
| `MAP` | `DM_Banque` | Start map without `.unr`. |
| `MAP_NAME` | empty | Optional readable name for `MapName`; looked up in `System/MapList.ini` when empty. |
| `GAME_TYPE` | `dm` | `dm`, `tdm`, `ctf`, `hunt`, `sabotage`, or `powerup`. |
| `MAX_PLAYERS` | `8` | Maximum players (`NP`). |
| `FRAG_LIMIT` | `20` | Frag/points limit (`FR`), `0` for none. |
| `TIME_LIMIT` | `15` | Time limit in minutes (`TI`), `0` for none. |
| `FRIENDLY_FIRE` | `false` | `true` enables friendly fire (`FF=1`). |
| `SERVER_PASSWORD` | empty | Optional join password (`GamePassword`). Leave empty for a public server. Admin Password is separate and does not make the server private. |
| `ADMIN_PASSWORD` | empty | Optional admin password. Grants admin rights when joining with `?Password=<admin password>`, but does not set a join password. |
| `MUTATORS` | empty | Optional comma-separated extra mutator classes, no spaces. |
| `LAN_MODE` | `true` | `true` adds `?LAN` and disables master uplink; `false` uses `?GS=1` and keeps the InsideXIII master server setup. |
| `QUERY_PORT` | `7778` | UDP query/listing port. Default `7778` (game port `7777` + 1). Change this in the panel if your game port is different, and allocate it as UDP. |

### Game types

| `GAME_TYPE` | Mode | `GameIdx` | Game class |
| --- | --- | --- | --- |
| `dm` | Deathmatch | `0` | `XIIIMP.XIIIMPGameInfo` |
| `tdm` | Team Deathmatch | `1` | `XIIIMP.XIIIMPTeamGameInfo` |
| `ctf` | Capture The Flag | `2` | `XIIIMP.XIIIMPCTFGameInfo` |
| `hunt` | The Hunt | `3` | `XIIIMP.XIIIMPDuckGameInfo` |
| `sabotage` | Sabotage | `4` | `XIIIMP.XIIIMPBombGame` |
| `powerup` | Power Up | `5` | `XIIIMP.XIIIMPGameInfo` + `XIIIMP.MarioMutator` |

### Maps

Maps from the all-in-one patch / patch 1.4 (from `System/MapList.ini`):

| `MAP` | Name | `MAP` | Name |
| --- | --- | --- | --- |
| `DM_Banque` | Winslow Bank | `CTF_Base` | USS-Patriot |
| `DM_Base_XBox` | Platform 02 | `CTF_Sanc` | XX |
| `DM_Base` | Platform 03 | `CTF_Snow` | Kellownee |
| `DM_Base2` | AFM-10 | `CTF_Toits` | New York |
| `DM_Hual1` | Emerald | `CTF_Temple` | Temple |
| `DM_Amos` | FBI | `SB_USA2` | Docks |
| `DM_Pal` | Bristol Suites | `SB_Hual1a` | Choland |
| `DM_Spads_XBox` | SPADS | `SB_Camp` | Camp |
| `DM_Spads` | SPADS 2 | `DM_USA2_demo` | Docks |
| `DM_PRock` | Plain Rock | `DM_Hual04a` | Hualpar |
| `DM_Warehouse` | Warehouse 33 | `DM_PRock01a` | Asylum |
| `DM_USA01` | USA | `DM_SM01` | SS-419 |
| `DM_LostTemple` | Lost Temple | | |

## Server configuration and Engine.dll patch

The GOG release alone does not include `System/IpDrvPlus.u`. Install the XIII All-In-One Installer with the **XIII+ (Multiplayer Patch)** option to get it. This file adds the InsideXIII master server uplink and the configurable `UdpServerQueryPlus` actor. The expected file is 92,447 bytes with SHA-256 `ce0a735cc13fbff73c82a522b98cc638df1927b3206a7ce809a4c50bd01c7146`.

On every start the entrypoint rebuilds `System/Server.ini` from `System/XIII.ini`, so panel settings always overwrite old values. Do not edit `Server.ini` by hand; edit `XIII.ini` if you want to change the base template. The setup script:

- sets `[URL] Port` to the panel game port
- sets `[Engine.AccessControl] GamePassword` from `SERVER_PASSWORD` and `AdminPassword` from `ADMIN_PASSWORD`, so empty values clear any old passwords from the template
- removes the stock `IpDrv.UdpServerQuery` actor and adds `ServerActors=IpDrvPlus.UdpServerQueryPlus`
- sets `[IpDrvPlus.UdpServerQueryPlus] BindingPort` to `QUERY_PORT`
- ensures `ServerActors=IpDrv.UdpBeacon` is present
- removes the dead Ubisoft master server actors
- with `LAN_MODE=true`, removes `IpDrvPlus.MasterServerUplink`
- with `LAN_MODE=false`, adds `IpDrvPlus.MasterServerUplink` and sets `[LibHTTP.HttpSock] sHostname=master.insidexiii.com` for the community master server. For the full InsideXIII listing configuration (HTTP redirects/download settings), see the InsideXIII server guide.

The entrypoint also patches `IpDrvPlus.u` so `UdpServerQueryPlus` accepts any valid query port. The original InsideXIII build only allows `BindingPort` in the range `7000`–`10000` and otherwise falls back to `7099`. The patch changes that range to `1`–`65535`:

- Original SHA-256: `ce0a735cc13fbff73c82a522b98cc638df1927b3206a7ce809a4c50bd01c7146`
- Patched SHA-256: `0d7268fcf9332aa881da43720d4830906580eb26a834c03eeddc0f11ef0b195c`

A backup is kept as `System/IpDrvPlus.u.orig`. An unknown `IpDrvPlus.u` version stops the server with a clear error instead of silently using the wrong query port.

## Join and admin passwords

- `SERVER_PASSWORD` is the **join password** (`GamePassword`). Leave it empty for an open server.
- `ADMIN_PASSWORD` is only for **admin rights**. Setting it does not make the server private and does not add a join password prompt.
- Both values are written into `System/Server.ini` on every start; old values from `XIII.ini` are overwritten.
- To join as admin on an open server, connect normally and use the console command `SWITCHLEVEL <server-ip>:<port>?Password=<admin password>`.
- If a join password is set, the game prompts for it before joining; the admin password also works at that prompt and logs the player in as admin.

XIII's stock patch 1.4 `Engine.dll` crashes in dedicated mode right after `Game engine initialized` with:

```text
General protection fault!
History: UGameEngine::Init <- UServerCommandlet::Main
```

The entrypoint patches only the known unpatched file:

- Original SHA-256: `92839b5036c001b267f29654930facabdeaf3ae3ebb15ac531d5c3dd0757312c`
- Patched SHA-256: `3bc904e971d824e4000734c4f464c126eb9b8f3d12dd0e944f9f36e0523bc710`

A backup is kept as `System/Engine.dll.orig`. Unknown/already-patched variants are left untouched with a warning. Clients do not need this patch.

## Stopping

The egg's stop command sends `quit` to the server console. The entrypoint also traps container stop signals, terminates the Wine process group, runs `wineserver -k`, and stops its Xvfb instance.
