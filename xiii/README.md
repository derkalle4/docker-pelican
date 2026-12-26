# Pelican / Pterodactyl XIII dedicated server

This egg runs the classic **XIII (2003)** dedicated server (`System/UCC.exe server`) under Wine. XIII has no native Linux server and is not available through SteamCMD, so the image does **not** ship game files. The 2020 remake is not supported.

## Quick start

1. Install classic XIII with **patch 1.4** (GOG release) or use the InsideXIII standalone dedicated server + **Update Files 2018**.
2. Keep only the server files in the game folder and zip their contents directly - do not put the outer `XIII/` folder at the start of the zip:

   ```text
   xiii_server.zip
   ├── Maps/
   ├── Skins/
   ├── Sounds/
   ├── StaticMeshes/
   ├── system/          # may also be System/
   │   ├── Engine.dll
   │   ├── MapList.ini
   │   ├── UCC.exe
   │   ├── XIII.ini
   │   └── ...
   └── Textures/
   ```

   Remove `Cache/`, `Help/`, `Logs/`, `Save/`, `Video/`, all GOG files and shortcuts, `webcache.zip`, and `XIII Windows 10 Edition Setup.exe`. For example:

   ```bash
   cd ~/Games/gog/xiii/drive_c/GOG\ Games/XIII
   zip -r ~/xiii_server.zip Maps Skins Sounds StaticMeshes system Textures
   ```

3. Host the zip at a direct-download URL and set `DOWNLOAD_URL` to that URL before installing/reinstalling the egg.
4. Allocate UDP `7777` (game port) and UDP `7099` (query port). UDP `8777` is only needed for LAN discovery.
5. Set the desired variables and start the server. A successful start logs `UdpServerQuery(crt): Port 7099 successfully bound.` and `Game engine initialized`. Use `LAN_MODE=false` for InsideXIII online mode (`?GS=1`); `LAN_MODE=true` is for LAN/direct-IP play.
6. On the client, start XIII (same patch/version), press **F2**, and run `SWITCHLEVEL <server-ip>` (use `<server-ip>:<port>` if the game port is not `7777`). The server can also be joined through its IP or the InsideXIII server list when online mode is configured.

Reinstalling downloads and extracts the archive again; existing `System/Server.ini` and other files not present in the archive are kept.

## Ports

| Port | Protocol | Purpose |
| --- | --- | --- |
| `7777` | UDP | Game port, set by the panel's `SERVER_PORT` (`-port=`) |
| `7099` | UDP | Server query/listing port. Fixed at `7099` and cannot follow `SERVER_PORT`. |
| `8777` | UDP | LAN browser beacon. Needed for LAN discovery/broadcast. |

Allocate the game port and `7099` in the panel. If you want LAN broadcast discovery, the container needs a LAN-reachable address (for example host networking); direct-IP joining works with port mappings.

## Startup

The default startup command in the egg builds the same map URL as XIII's own `ServerLauncher.exe`:

```bash
cd System && exec wine UCC.exe server "${XIII_MAP_FILE}?GameIdx=${XIII_GAME_INDEX}?MapName=${XIII_MAP_NAME}?NP={{MAX_PLAYERS}}?FF=${XIII_FRIENDLY_FIRE}?FR={{FRAG_LIMIT}}?TI={{TIME_LIMIT}}?Game=${XIII_GAME_CLASS}?AdminPassword={{ADMIN_PASSWORD}}?Password={{SERVER_PASSWORD}}?SN=${XIII_SERVER_NAME}?Mutator=${XIII_MUTATOR}${XIII_MODE_OPTION}" -port={{SERVER_PORT}} ini=Server.ini log=server.log
```

The entrypoint prepares the `XIII_*` helper variables from the panel variables, for example mapping `GAME_TYPE=ctf` to `GameIdx=2` and `Game=XIIIMP.XIIIMPCTFGameInfo`. Spaces and `?` in server/map names are replaced with `_` to keep the Unreal map URL valid.

A successful start logs `UdpServerQuery(crt): Port 7099 successfully bound.` and `Game engine initialized`.

## Variables

| Variable | Default | Description |
| --- | --- | --- |
| `DOWNLOAD_URL` | example URL | Hidden `DOWNLOAD_URL` for the server archive. |
| `SERVER_NAME` | `XIII_Server` | Name shown in the server browser. Only letters, numbers, `_`, and `-` are allowed. |
| `MAP` | `DM_Banque` | Start map without `.unr`. |
| `MAP_NAME` | empty | Optional readable name for `MapName`; looked up in `System/MapList.ini` when empty. |
| `GAME_TYPE` | `dm` | `dm`, `tdm`, `ctf`, `hunt`, `sabotage`, or `powerup`. |
| `MAX_PLAYERS` | `8` | Maximum players (`NP`). |
| `FRAG_LIMIT` | `20` | Frag/points limit (`FR`), `0` for none. |
| `TIME_LIMIT` | `15` | Time limit in minutes (`TI`), `0` for none. |
| `FRIENDLY_FIRE` | `false` | `true` enables friendly fire (`FF=1`). |
| `SERVER_PASSWORD` | empty | Optional join password. |
| `ADMIN_PASSWORD` | empty | Optional admin password. |
| `MUTATORS` | empty | Optional comma-separated extra mutator classes, no spaces. |
| `LAN_MODE` | `true` | `true` adds `?LAN` and disables master uplink; `false` uses `?GS=1` and keeps the InsideXIII master server setup. |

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

Maps shipped with patch 1.4 (from `System/MapList.ini`):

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

On first start the entrypoint copies `System/XIII.ini` to `System/Server.ini` if it does not exist, sets `[URL] Port` to the panel port, and removes the dead Ubisoft master server actors.

- With `LAN_MODE=true`, the `IpDrvPlus.MasterServerUplink` actor is also removed.
- With `LAN_MODE=false`, `IpDrvPlus.MasterServerUplink` is kept/added and `[LibHTTP.HttpSock] sHostname=master.insidexiii.com` is set for the community master server. For the full InsideXIII listing configuration (HTTP redirects/download settings), see the InsideXIII server guide.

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
