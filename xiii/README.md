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
6. Set the desired variables and start the server. Use the [server configuration](#server-configuration) section below to choose settings, a game mode and a map. On every start the entrypoint automatically rebuilds `System/Server.ini` from `System/XIII.ini` and applies your ports and panel settings. With the defaults, a successful start logs `UdpServerQueryPlus(crt): Port 7778 successfully bound.` and `Game engine initialized`. Use `LAN_MODE=false` for InsideXIII online mode (`?GS=1`); `LAN_MODE=true` is for LAN/direct-IP play.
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

Do not use another server's query port as a game port. The server uses `IpDrvPlus.UdpServerQueryPlus` for its query port and reports that port to the InsideXIII master server with `?QPort=` in online mode.

## Server configuration

You can configure a normal server entirely from the panel's Startup tab. The settings are split into panel variables, game modes, maps and an optional set of advanced file settings.

### Configuration files

| File | Role | Should you edit it? |
| --- | --- | --- |
| `System/XIII.ini` | Base template for the server. It also holds settings that have no panel variable. | Yes, for advanced settings. Stop the server before editing it. |
| `System/Server.ini` | Working configuration used by the server. It is rebuilt from `XIII.ini` on every start. | No. Manual changes are overwritten on the next start. |
| `System/MapList.ini` | List of maps and their readable names. | Usually no. It is read automatically when `MAP_NAME` is empty. |

The startup command applies the game rules, server name and map through the Unreal map URL. Passwords are written to `Server.ini` separately. In both cases, the panel values override the matching values in the template, even if the file still shows old values.

On every start, the entrypoint also rebuilds these network and listing settings in `Server.ini`:

- sets `[URL] Port` to the panel game port;
- sets `[Engine.AccessControl] GamePassword` from `SERVER_PASSWORD` and `AdminPassword` from `ADMIN_PASSWORD`. Empty panel values clear old values from the template;
- removes the stock query actor and adds `ServerActors=IpDrvPlus.UdpServerQueryPlus`;
- sets `[IpDrvPlus.UdpServerQueryPlus] BindingPort` to `QUERY_PORT` and `GameName=XIII`;
- ensures `ServerActors=IpDrv.UdpBeacon` is present;
- removes the dead Ubisoft master server actors;
- with `LAN_MODE=true`, removes `IpDrvPlus.MasterServerUplink`;
- with `LAN_MODE=false`, adds `IpDrvPlus.MasterServerUplink` and sets `[LibHTTP.HttpSock] sHostname=master.insidexiii.com` for the InsideXIII master server.

### Panel settings

These are the variables shown in the panel. Most servers only need `MAP`, `GAME_TYPE`, `QUERY_PORT` and `LAN_MODE`.

| Variable | Default | Accepted values | What it does |
| --- | --- | --- | --- |
| `DOWNLOAD_URL` | Example URL | Direct URL to a `.zip`, `.tar.gz` or `.tar.xz` archive | Hidden install-time setting for the server archive. The archive must contain `System/UCC.exe` (or `system/UCC.exe`) at its root. |
| `SERVER_NAME` | `XIII_Server` | 1-50 characters: letters, numbers, `_`, `-` and `.` | Name shown in the server browser and server status. |
| `MAP` | `DM_Banque` | A map code from the [map list](#maps), without `.unr` | Starting map. |
| `MAP_NAME` | empty | Up to 60 characters, or empty | Optional readable map name. When empty, the name is read from `MapList.ini`. Spaces and `?` in the URL are replaced with `_`. |
| `GAME_TYPE` | `dm` | `dm`, `tdm`, `ctf`, `hunt`, `sabotage` or `powerup` | Game mode. See [game modes](#game-modes). |
| `MAX_PLAYERS` | `8` | 1-16 | Maximum number of players (`NP`). |
| `FRAG_LIMIT` | `20` | 0-9999 | Frag or point limit (`FR`). `0` means no limit. Not every mode is won by frags. |
| `TIME_LIMIT` | `15` | 0-9999 | Time limit in minutes (`TI`). `0` means no limit. |
| `FRIENDLY_FIRE` | `false` | `true` or `false` | Allows players to hurt teammates in team modes when `true` (`FF=1`). |
| `SERVER_PASSWORD` | empty | Up to 32 characters, or empty | Password required to join (`GamePassword`). Leave empty for an open server. It is separate from the admin password. |
| `ADMIN_PASSWORD` | empty | Up to 32 characters, or empty | Password used to join with admin rights (`AdminPassword`). It does not make the server private. Leave empty to disable admin login. |
| `MUTATORS` | empty | Comma-separated class names, up to 128 characters, no spaces | Extra Unreal mutator classes. These are added after the mode's own mutator, if it has one. |
| `LAN_MODE` | `true` | `true` or `false` | `true` adds `?LAN` and removes the InsideXIII master uplink. `false` adds `?GS=1` and keeps the InsideXIII setup. Direct-IP joining works in both modes. |
| `QUERY_PORT` | `7778` | UDP port 1024-65535, different from the game port | Query and listing port. Allocate it as UDP in the panel. |

### Join and admin passwords

- `SERVER_PASSWORD` is the **join password**. When it is set, the launch URL gets `IsPrivate=Y` and players must enter the password before joining.
- `ADMIN_PASSWORD` only grants **admin rights**. Setting it does not make the server private and does not replace the join password.
- Both passwords are written to `System/Server.ini` on every start. Old values in `XIII.ini` or `Server.ini` are overwritten.
- To join as an admin on an open server, connect normally and use the game console command `SWITCHLEVEL <server-ip>:<port>?Password=<admin password>`.
- On a server with a join password, the game asks for the password when you connect. The admin password also works at that prompt and gives you admin rights.

### Game modes

Choose the mode with `GAME_TYPE`. The entrypoint converts the value into the matching `GameIdx` and game class for the launch URL.

| `GAME_TYPE` | Mode | Format | Goal | Notes |
| --- | --- | --- | --- | --- |
| `dm` | Deathmatch | Free-for-all | Score the most points before the frag or time limit. | Uses `GameIdx=0` and `XIIIMP.XIIIMPGameInfo`. |
| `tdm` | Team Deathmatch | Two teams | The team with the highest combined score wins. | Uses `GameIdx=1` and `XIIIMP.XIIIMPTeamGameInfo`. `FRIENDLY_FIRE` applies to teammates. |
| `ctf` | Capture The Flag | Two teams | Take the enemy flag to your base while defending your own. | Uses `GameIdx=2` and `XIIIMP.XIIIMPCTFGameInfo`. |
| `hunt` | The Hunt | Free-for-all | Shoot the moving target to earn points. It gets smaller after each hit, and touching it kills you. | Uses `GameIdx=3` and `XIIIMP.XIIIMPDuckGameInfo`. Only hits on the target score points. |
| `sabotage` | Sabotage | Two teams: attackers and defenders | Attackers try to destroy all objectives with bombs before time runs out. Defenders try to stop them. | Uses `GameIdx=4` and `XIIIMP.XIIIMPBombGame`. The frag limit does not decide the match. |
| `powerup` | Power Up | Free-for-all Deathmatch variant | Earn points while using temporary special power-ups. | Uses `GameIdx=5`, the Deathmatch game class and `XIIIMP.MarioMutator` by default. |

### Maps

The tables list 25 maps found in `System/MapList.ini` from the patch 1.4 / All-In-One files. Put the `MAP` code in the panel without `.unr`. Leave `MAP_NAME` empty to use the readable name from the table.

Use `DM_` maps for `dm`, `tdm`, `powerup` and `hunt`. Use `CTF_` maps for `ctf` and `SB_` maps for `sabotage`. Test other combinations before opening the server.

#### Deathmatch maps

| `MAP` | Name |
| --- | --- |
| `DM_Banque` | Winslow Bank |
| `DM_Base_XBox` | Platform 02 |
| `DM_Base` | Platform 03 |
| `DM_Base2` | AFM-10 |
| `DM_Hual1` | Emerald |
| `DM_Amos` | FBI |
| `DM_Pal` | Bristol Suites |
| `DM_Spads_XBox` | SPADS |
| `DM_Spads` | SPADS 2 |
| `DM_PRock` | Plain Rock |
| `DM_Warehouse` | Warehouse 33 |
| `DM_USA01` | USA |
| `DM_LostTemple` | Lost Temple |

#### Capture The Flag maps

| `MAP` | Name |
| --- | --- |
| `CTF_Base` | USS-Patriot |
| `CTF_Sanc` | XX |
| `CTF_Snow` | Kellownee |
| `CTF_Toits` | New York |
| `CTF_Temple` | Temple |

#### Sabotage maps

| `MAP` | Name |
| --- | --- |
| `SB_USA2` | Docks |
| `SB_Hual1a` | Choland |
| `SB_Camp` | Camp |

#### Additional Deathmatch maps

| `MAP` | Name |
| --- | --- |
| `DM_USA2_demo` | Docks |
| `DM_Hual04a` | Hualpar |
| `DM_PRock01a` | Asylum |
| `DM_SM01` | SS-419 |

#### Default `System/MapList.ini`

`System/MapList.ini` comes with the patch 1.4 / All-In-One files. The egg does not generate it or overwrite it during install/reinstall, so deleting entries on the server also removes them from the local file. Keep this stock reference so you can restore entries later.

- `MapReadableName` is the readable name used when `MAP_NAME` is empty.
- `MapUnrName` is the map filename, matching the `MAP` panel value plus `.unr`.
- `NbPlayers` is only the stock suggested player count for the map. It is not a server limit and is not used by the egg. Set `MAX_PLAYERS` in the panel to control the actual slot limit (up to 16).
- `bDeathMatchOnly` and the platform flags (`bOnXBox`, `bOnPC`, `bOnCube`, `bOnPS2`) are stock menu/legacy metadata; keep them as shown if you restore the default list.

Stop the server before editing `System/MapList.ini`. If you delete a map from the file, you can still start it by setting `MAP` and `MAP_NAME` explicitly in the panel.

```ini
[Engine.MapList]
MapListInfo=(MapReadableName="Winslow Bank",MapUnrName="DM_Banque.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="Platform 02",MapUnrName="DM_Base_XBox.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=false,bOnPS2=false)
MapListInfo=(MapReadableName="Platform 03",MapUnrName="DM_Base.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="AFM-10",MapUnrName="DM_Base2.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="Emerald",MapUnrName="DM_Hual1.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="FBI",MapUnrName="DM_Amos.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="Bristol Suites",MapUnrName="DM_Pal.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="SPADS",MapUnrName="DM_Spads_XBox.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=false,bOnPS2=false)
MapListInfo=(MapReadableName="SPADS 2",MapUnrName="DM_Spads.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="Plain Rock",MapUnrName="DM_PRock.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="Warehouse 33",MapUnrName="DM_Warehouse.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="USS-Patriot",MapUnrName="CTF_Base.unr",NbPlayers=8,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="XX",MapUnrName="CTF_Sanc.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="Kellownee",MapUnrName="CTF_Snow.unr",NbPlayers=8,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="New York",MapUnrName="CTF_Toits.unr",NbPlayers=8,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=true)
MapListInfo=(MapReadableName="Temple",MapUnrName="CTF_Temple.unr",NbPlayers=8,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=true,bOnPS2=false)
MapListInfo=(MapReadableName="Docks",MapUnrName="SB_USA2.unr",NbPlayers=8,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=false,bOnPS2=false)
MapListInfo=(MapReadableName="Docks",MapUnrName="DM_USA2_demo.unr",NbPlayers=8,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=false,bOnPS2=false)
MapListInfo=(MapReadableName="Choland",MapUnrName="SB_Hual1a.unr",NbPlayers=8,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=false,bOnPS2=false)
MapListInfo=(MapReadableName="Camp",MapUnrName="SB_Camp.unr",NbPlayers=8,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=false,bOnPS2=false)
MapListInfo=(MapReadableName="Hualpar",MapUnrName="DM_Hual04a.unr",NbPlayers=5,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=false,bOnPS2=false)
MapListInfo=(MapReadableName="Asylum",MapUnrName="DM_PRock01a.unr",NbPlayers=5,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=false,bOnPS2=false)
MapListInfo=(MapReadableName="USA",MapUnrName="DM_USA01.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=false,bOnPS2=false)
MapListInfo=(MapReadableName="SS-419",MapUnrName="DM_SM01.unr",NbPlayers=4,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=false,bOnPS2=false)
MapListInfo=(MapReadableName="Lost Temple",MapUnrName="DM_LostTemple.unr",NbPlayers=6,bDeathMatchOnly=false,bOnXBox=true,bOnPC=true,bOnCube=false,bOnPS2=false)
```

### Example setups

All examples need both the game port and `QUERY_PORT` allocated as UDP. These examples only list the values to change from the defaults.

| Setup | Values to set | Result |
| --- | --- | --- |
| Public Deathmatch | `GAME_TYPE=dm`, `MAP=DM_Banque`, `LAN_MODE=false` | Standard 8-player Deathmatch with a 20-frag and 15-minute limit. Online mode is ready for InsideXIII. |
| Private Capture The Flag | `GAME_TYPE=ctf`, `MAP=CTF_Temple`, `LAN_MODE=false`, a value for `SERVER_PASSWORD` | Players need the join password. Add `ADMIN_PASSWORD` if you want in-game admin login. |
| LAN Team Deathmatch | `GAME_TYPE=tdm`, `MAP=DM_Base2`, `LAN_MODE=true` | Local network play with direct-IP joining. Give clients the container IP and game port. UDP `8777` is needed for LAN browser discovery. |

### Launch command

The egg's default startup command builds the same map URL as XIII's own `ServerLauncher.exe`:

```bash
cd System && exec wine UCC.exe server "${XIII_MAP_FILE}?GameIdx=${XIII_GAME_INDEX}?MapName=${XIII_MAP_NAME}?NP={{MAX_PLAYERS}}?FF=${XIII_FRIENDLY_FIRE}?FR={{FRAG_LIMIT}}?TI={{TIME_LIMIT}}?Game=${XIII_GAME_CLASS}?SN=${XIII_SERVER_NAME}?Mutator=${XIII_MUTATOR}?QPort=${XIII_QUERY_PORT}?IsPrivate=${XIII_IS_PRIVATE}${XIII_MODE_OPTION}" -port=${XIII_GAME_PORT} ini=Server.ini log=server.log
```

The entrypoint fills the `XIII_*` helper values from the panel variables. It maps `GAME_TYPE` to `GameIdx` and the game class, replaces spaces and `?` in names with `_`, validates the ports, and uses game port + 1 when `QUERY_PORT` is empty. `XIII_IS_PRIVATE` is `Y` only when `SERVER_PASSWORD` is set. Game passwords are written to `Server.ini` instead of being placed in this command.

### Advanced Server.ini settings

These settings are optional. Change them in `System/XIII.ini`, not `System/Server.ini`. Most `Server.ini` entries are client display, audio, editor or old platform settings and do not affect a hosted server.

| Section and key | Default | What it does | Guidance |
| --- | --- | --- | --- |
| `[IpDrv.TcpNetDriver]` `ConnectionTimeout`, `InitialConnectTimeout` | `60` seconds | How long the server waits for a connecting client and how long an inactive connection is kept. | Keep the defaults. Raise them only if players with slow connections are dropped, because dead slots are held longer. |
| `[IpDrv.TcpNetDriver]` `NetServerMaxTickRate`, `NetServerMinTickRate` | `80` | How many network updates the server sends each second. | Keep the defaults. Lower values can use less CPU and bandwidth, but movement and hits can feel less smooth. |
| `[IpDrv.TcpNetDriver]` `MaxClientRate`, `MaxInternetClientRate` | `15000`, `10000` | Per-client network rate limits. | Keep the defaults unless you have measured a bandwidth problem. Raising them can use much more traffic per player. Lowering them can cause lag. |
| `[IpDrv.TcpNetDriver]` `AllowDownloads` | `True` | Allows clients to download missing game files from the server or its redirect. | Keep it on when players need custom maps or mutators. Turn it off when you do not serve custom files or do not want clients downloading from the server. |
| `[IpDrv.TcpNetDriver]` `DownloadManagers` | `IpDrv.HTTPDownload`, then `Engine.ChannelDownload` | Chooses how missing files are sent: web redirect first, then the game connection. | Leave the default order unless you are changing the download setup on purpose. |
| `[IpDrv.HTTPDownload]` `RedirectToURL`, `UseCompression` | `http://redirect.insidexiii.com/`, `True` | Web address used for client downloads and whether compressed files are supported. | Change only if you host custom files yourself. Only serve files you control and trust. Otherwise keep the InsideXIII defaults. |
| `[IpDrv.UdpBeacon]` `DoBeacon`, `BeaconTime`, `BeaconTimeout` | `True`, `0.50`, `5.0` | Turns the LAN browser beacon on or off and controls its timing. | Keep the defaults for LAN discovery. Set `DoBeacon=False` only if you do not want LAN browser broadcasts. Direct-IP joining still works. |
| `[Engine.GameInfo]` `bLowGore`, `bVeryLowGore` | `False` | Controls the game's reduced-gore flags. | Set these when you want lower gore for the whole server. Test the result with a client. |
| `[Engine.GameEngine]` `ServerPackages` | `GamePlay`, `XIII`, `XIIIMP`, `XIIIMPPlus` | Packages the server sends to clients. | Keep the existing entries. A custom mutator package may also need to be added here. Use the package name without `.u`. |

The entrypoint does not overwrite these settings, so values copied from `XIII.ini` stay active. The panel variables still override the rules, map and server name in the launch URL, and they set the passwords in `Server.ini`.

#### Sections to leave alone

| Section or setting | Why |
| --- | --- |
| `[URL] Port`, `[Engine.AccessControl]`, `[Engine.GameEngine] ServerActors`, `[IpDrvPlus.UdpServerQueryPlus]`, `[LibHTTP.HttpSock] sHostname`, `[Engine.GameReplicationInfo] ServerName` | Managed by the entrypoint or the launch URL. Change the matching panel setting instead. |
| `[IpDrv.UdpServerQuery]`, `[IpServer.UdpServerQuery]`, `[Engine.MatchMakingServers]` | Old stock or Ubisoft listing settings. This setup uses the IpDrvPlus actors and InsideXIII instead. |
| `[XIIIMPGameCfg.XIIIMenuMultiLANHostRestricted]`, `[XIIIMPGameCfg.XIIIMenuMultiProfilePlus]` | Saved settings for the game's graphical LAN host menu. The dedicated server does not use them. |
| `[WinDrv.WindowsClient]`, `[D3DDrv.D3DRenderDevice]`, Xbox, audio, input and `[Editor.EditorEngine]` | Client display, audio, input and editor settings. They do not configure the dedicated server. |
| `[IpDrv.TcpipConnection]` `SimPacketLoss`, `SimLatency` | Artificial packet loss and delay for network testing. Keep both at `0` for normal play. |
| `[UWeb.WebServer]` `bEnabled` | Old Unreal web server. It is disabled and not needed for panel management. Keep it disabled. |

#### Changing an advanced setting

1. Stop the server from the panel.
2. Open `System/XIII.ini` and find the existing section, for example `[IpDrv.TcpNetDriver]`.
3. Change the key there. If a key is missing, add it under the correct existing section. Do not create a second copy of the section.
4. Start the server. The entrypoint generates a fresh `System/Server.ini` with your value and the panel overrides applied.

## Technical requirements and patches

### IpDrvPlus.u and the query port

The GOG release alone does not include `System/IpDrvPlus.u`. Install the XIII All-In-One Installer with the **XIII+ (Multiplayer Patch)** option to get it. This file adds the InsideXIII master server uplink and the configurable `UdpServerQueryPlus` actor. The expected file is 92,447 bytes with SHA-256 `ce0a735cc13fbff73c82a522b98cc638df1927b3206a7ce809a4c50bd01c7146`.

The entrypoint patches `IpDrvPlus.u` so `UdpServerQueryPlus` accepts any valid query port. The original InsideXIII build only allows `BindingPort` in the range `7000`-`10000` and otherwise falls back to `7099`. The patch changes that range to `1`-`65535`:

- Original SHA-256: `ce0a735cc13fbff73c82a522b98cc638df1927b3206a7ce809a4c50bd01c7146`
- Patched SHA-256: `0d7268fcf9332aa881da43720d4830906580eb26a834c03eeddc0f11ef0b195c`

A backup is kept as `System/IpDrvPlus.u.orig`. An unknown `IpDrvPlus.u` version stops the server with a clear error instead of silently using the wrong query port. For the full InsideXIII listing configuration (HTTP redirects and download settings), see the InsideXIII server guide.

### Engine.dll dedicated server patch

XIII's stock patch 1.4 `Engine.dll` crashes in dedicated mode right after `Game engine initialized` with:

```text
General protection fault!
History: UGameEngine::Init <- UServerCommandlet::Main
```

The entrypoint patches only the known unpatched file:

- Original SHA-256: `92839b5036c001b267f29654930facabdeaf3ae3ebb15ac531d5c3dd0757312c`
- Patched SHA-256: `3bc904e971d824e4000734c4f464c126eb9b8f3d12dd0e944f9f36e0523bc710`

A backup is kept as `System/Engine.dll.orig`. Unknown or already-patched variants are left untouched with a warning. Clients do not need this patch.

## Stopping

The egg's stop command sends `quit` to the server console. The entrypoint also traps container stop signals, terminates the Wine process group, runs `wineserver -k`, and stops its Xvfb instance.
