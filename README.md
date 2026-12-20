# Claude Code in Docker

[Claude Code](https://docs.claude.com/en/docs/claude-code) op je eigen server, te bedienen vanuit de browser:

- **Projectmenu in de browser**: kies een project en ga verder met je laatste gesprek, start een nieuw gesprek of kies een eerder gesprek.
- **Blijft draaien als je de browser sluit.** Elk project draait in een eigen tmux-sessie. Open je de pagina opnieuw, dan zie je met 🟢 welke projecten nog draaien en koppel je er weer aan.
- **Blijvende home-map**: login, instellingen en gesprekken blijven bewaard als je de container opnieuw bouwt.

## Opbouw

Er zijn twee containers:

| Container | Wat | Map |
|---|---|---|
| `claude-code` | De werkomgeving: Claude Code, git, GitHub CLI, tmux, Docker-client met Compose, Python (met bibliotheken voor pdf, Word, Excel en PowerPoint, en uv voor een venv per project), pandoc en LibreOffice (zonder schermen) om documenten om te zetten, en handige CLI-tools zoals jq, yq, sqlite3, rsync, shellcheck en adb. Hier draaien je gesprekken en staan je projecten (`/workspace`). | `claude-code/` |
| `claude-web` | De browserterminal ([ttyd](https://github.com/tsl0922/ttyd)) met het projectmenu (`claude-menu.sh`, met fzf). Via `docker exec` start of opent hij Claude in `claude-code`. | `claude-web/` |

```
browser ──► claude-web (ttyd :7681, menu) ──docker exec──► claude-code (tmux ► claude)
```

Door die splitsing heeft alleen `claude-web` de Docker-socket nodig. Claude zelf heeft er geen toegang toe, tenzij je dat [bewust aanzet](#docker-socket-voor-claude-code-optioneel).

Wil je helemaal geen Docker-socket, dan kan het ook in één container: zie [Eén container, zonder Docker-socket](#één-container-zonder-docker-socket).

## Installatie

```bash
git clone https://github.com/rvanderend/claude-code-docker.git
cd claude-code-docker
cp .env.example .env
nano .env        # paden, PUID/PGID, DOCKER_GID, inlog voor de webterminal

# Mappen vooraf aanmaken, anders maakt Docker ze aan als root
mkdir -p /pad/naar/projects /pad/naar/claude-home

docker compose up -d --build
```

Handige waarden voor `.env`:

```bash
id -u; id -g                            # PUID / PGID
getent group docker | cut -d: -f3       # DOCKER_GID
```

Open daarna **http://localhost:7681** en log in met `WEB_USER` en `WEB_PASSWORD`. Draait de server ergens anders, lees dan eerst [Bereikbaar maken](#bereikbaar-maken).

De eerste keer: kies **🐚 Shell**, installeer Claude Code in de home-map en log in bij Anthropic:

```bash
curl -fsSL https://claude.ai/install.sh | bash
claude
```

Daarna werkt het menu voor alle projecten.

## Het menu

Typ om te zoeken, Enter om te kiezen.

| Keuze | Wat er gebeurt |
|---|---|
| 📁 *project* | Git-repo in `/workspace`, er draait nu niets |
| 🟢 *project* | Er draait al een tmux-sessie voor dit project |
| ➕ Nieuw project aanmaken | Maakt `/workspace/<naam>` met `git init` en start Claude daarin |
| 🐚 Shell (/workspace) | Gewone shell in tmux-sessie `main` |
| ⏻ Sluiten | Menu afsluiten |

Na het kiezen van een project:

- **Er draait nog niets**: *Verdergaan (laatste gesprek)*, *Nieuwe sessie* of *Kies een eerder gesprek*.
- **Er draait al iets (🟢)**: *Open lopende sessie*. Of start een extra gesprek of een eerder gesprek in een nieuw venster van dezelfde sessie.

Elk browsertabblad heeft zijn eigen actieve venster. Zo kun je twee gesprekken van hetzelfde project naast elkaar open hebben: wisselen in het ene tabblad verandert het andere niet. (Achter de schermen krijgt elk tabblad een eigen tmux-sessie in de groep van het project, `<project>+<nummer>`, die bij loskoppelen weer verdwijnt, ook als je het tabblad sluit.)

### Tabbalk

Bovenaan de pagina staat een balk met alle open gesprekken, van alle projecten:

- **🏠** gaat terug naar het projectmenu (in een gesprek: loskoppelen, Claude draait door). In het menu licht hij op.
- **Een tab per gesprek**: bovenaan het project, eronder de naam die Claude het gesprek gaf. Tik of klik om erheen te gaan; Ctrl-klik of middelklik opent het in een nieuw tabblad. Passen ze niet, swipe dan opzij (op de laptop: muiswiel).
- **×** stopt een gesprek. Dat gaat in twee stappen: × wordt *Sluiten?*, klik nog een keer binnen 3 seconden. Het gesprek is daarna nog te hervatten met *Kies een eerder gesprek*.

De lijst komt via een tweede, onzichtbare verbinding met ttyd, waarop het menu in lijstmodus draait (`?arg=__lijst`). Die ververst elke 2 seconden en sluit als het tabblad op de achtergrond staat.

In een sessie:

| Toets | Actie |
|---|---|
| `Ctrl-b d` | Terug naar het menu (Claude draait door) |
| `Ctrl-b n` / `Ctrl-b p` | Volgend / vorig venster (gesprek) |
| `Ctrl-b c` | Nieuw venster met een shell |
| muiswiel | Scrollen |
| `Shift` + slepen | Tekst selecteren om te kopiëren |

De muis staat in tmux aan, voor scrollen en het wisselen van vensters. Daardoor selecteert gewoon slepen in de browser niets. Houd daarom `Shift` ingedrukt terwijl je selecteert.

Sluit je Claude af (`/exit`), dan sluit dat venster. Was het het laatste venster, dan stopt de sessie en kom je terug in het menu.

### Op een telefoon

De webterminal past zich aan de breedte van je telefoon aan. `claude-web` geeft ttyd daarvoor een eigen pagina met een viewport-tag, want die ontbreekt in de standaardpagina van ttyd.

Is het scherm smaller dan 60 tekens, dan toont het menu een genummerde lijst. Tik op een keuze, of typ een nummer en druk op Enter. Wil je altijd een van beide varianten, geef `claude-web` dan `MENU_STYLE=nummers` of `MENU_STYLE=fzf` mee als environment.

Op een touchscreen staat onderin een toetsenbalk met de toetsen die een telefoontoetsenbord mist:

| Toets | Actie |
|---|---|
| `Esc` `⇥` `⇧⇥` | Escape (Claude onderbreken), Tab, Shift-Tab (modus wisselen) |
| `Ctrl` | Plaktoets: tik erop en daarna op een letter, bv. `Ctrl` `c` |
| `←` `↑` `↓` `→` | Pijltjes, ook zonder dat het toetsenbord open is |
| `📋` | Plakken vanaf het klembord |
| `☰` | Terug naar het menu (`Ctrl-b d`), Claude draait door |
| `⌄` `⏎` | Toetsenbord verbergen, Enter |

#### Als app op het beginscherm (iPhone)

Open de site in Safari, tik op **Deel** → **Zet op beginscherm**. Daarna start hij schermvullend als app "Claude", met een eigen icoon.

- Zet je de app even weg, dan verbreekt iOS de verbinding. Kom je terug, dan verbindt de pagina opnieuw en koppelt hij direct weer aan de sessie die open stond. De pagina houdt die sessie en het venster bij in de URL (`?arg=<sessie>.<venster>`); daarvoor zet de `ttyd`-wrapper in het image `-a` aan.
- De app op het beginscherm deelt geen cookies met Safari. Log er dus één keer apart in, bij een login via Authelia met "onthoud mij".
- Plakken (`📋`) werkt alleen via HTTPS, dus achter een [reverse proxy](#bereikbaar-maken).

Testen zonder telefoon kan vanuit `claude-code`, als dat met [Playwright](#browsers-voor-claude-playwright) is gebouwd en claude-web kan bereiken. `claude-web/test-pwa.js` opent de webapp in WebKit als iPhone en controleert de tabbalk, de toetsenbalk, tikken in het menu, vegen in tmux, de sessie in de URL en opnieuw verbinden:

```bash
node claude-web/test-pwa.js                      # standaard http://claude-web:7681/, iPhone 15
CLAUDE_WEB_URL=http://claude-web:7681/ BROWSER=chromium DEVICE="iPhone SE" node claude-web/test-pwa.js
```

De test start geen Claude- of tmux-sessie; aan het eind kiest hij **⏻ Sluiten**. Een screenshot komt in `/tmp/claude-web-test`. Draait ttyd met `-c`, geef dan `WEB_USER` en `WEB_PASSWORD` mee. App-modus, het schermtoetsenbord en het verbreken op de achtergrond zijn alleen op een echte iPhone te testen.

Voor lange gesprekken lezen is **Remote Control** prettig (zie [Na een rebuild of herstart](#na-een-rebuild-of-herstart)): dan volg je een lopende sessie in de Claude-app.

## Bereikbaar maken

De webterminal geeft volledige toegang tot je projecten. Via de Docker-socket kan hij in feite ook bij de hele host. **Zet hem nooit onbeveiligd open naar internet.**

Standaard luistert hij alleen op `127.0.0.1:7681`, met inlog via `WEB_USER` en `WEB_PASSWORD`. Van daaruit heb je drie opties:

- **SSH-tunnel** (eenvoudigst): `ssh -L 7681:localhost:7681 gebruiker@server`, en open daarna http://localhost:7681.
- **Thuis- of kantoornetwerk**: zet `WEB_BIND=0.0.0.0` in `.env`. Alleen doen als het netwerk te vertrouwen is.
- **Reverse proxy met HTTPS en login** (bv. Traefik + Authelia): haal `ports:` weg en hang `claude-web` aan het netwerk van je proxy. Laat de proxy doorsturen naar poort `7681`. Voorbeeld voor Traefik:

  ```yaml
  claude-web:
    networks: [proxy]
    labels:
      - traefik.enable=true
      - traefik.http.routers.claude-web.rule=Host(`claude.example.com`)
      - traefik.http.routers.claude-web.entrypoints=https
      - traefik.http.routers.claude-web.middlewares=chain-authelia@file
      - traefik.http.services.claude-web.loadbalancer.server.port=7681
  ```

  Doet de proxy de login al, dan kun je `-c ${WEB_USER}:${WEB_PASSWORD}` uit `command:` halen.

## Eén container, zonder Docker-socket

Met twee containers kan wie de webterminal bereikt via de Docker-socket in feite bij de hele host. Met `docker-compose.single.yml` draaien ttyd en het menu in `claude-code` zelf. Er is dan geen `claude-web`, geen socket en geen `docker exec`: het menu start tmux en Claude rechtstreeks. Wie de webterminal bereikt, heeft dezelfde rechten als Claude in de container, niet meer.

```bash
docker compose -f docker-compose.single.yml up -d --build
```

- Het image is hetzelfde `claude-code`, met daarbij ttyd, de webapp en het menu uit `claude-web/` (via de bouwcontext `web`, zie de compose). Zonder die context komt er niets bij; `docker-compose.yml` werkt dus zoals altijd.
- `WEB=1` start de browserterminal op poort 7681, met dezelfde menu's, tabbalk en webapp.
- **Inloggen**: `WEB_USER` en `WEB_PASSWORD`, zoals bij `claude-web`. Doet een reverse proxy de login al, zet dan `WEB_NO_LOGIN=1` en laat de proxy naar poort 7681 van `claude-code` doorsturen (zie [Bereikbaar maken](#bereikbaar-maken)). Zonder login én zonder `WEB_NO_LOGIN=1` start de terminal niet.
- `WEB_ARGS` gaat mee naar ttyd, bijvoorbeeld `-O`: dan weigert ttyd websockets van een andere site.
- Remote Control werkt zoals hieronder beschreven.
- Gaat het om een bestaande compose-stack, neem dan de service uit `docker-compose.single.yml` over, met `context` en `additional_contexts` naar de mappen van deze repo. `additional_contexts` vraagt Docker Compose 2.17 of nieuwer.

## Zonder browser: console of `docker exec`

Je kunt ook direct in `claude-code`, via de console van Portainer of Dockge of met:

```bash
docker exec -it claude-code bash
```

In Portainer: **Containers** → **claude-code** → **>_ Console**, kies bij *Command* `/bin/bash`, vul bij *User* `node` in en klik **Connect**. Als root kom je in een andere home-map, zonder je Claude-login en gesprekken.

Valt de console bij elke container direct weg en praat Portainer via een socket-proxy (`-H tcp://socket-proxy:2375`)? Dan blokkeert de proxy het starten van de shell: in zijn log staat `403` bij `POST /exec/…/start`. Zet bij de socket-proxy `EXEC=1` (naast `POST=1`). Let op: daarmee kan alles wat de proxy bereikt commando's uitvoeren in al je containers.

Elke interactieve shell gaat automatisch naar tmux-sessie `main`. Het projectmenu zit in `claude-web`, dus hier start je Claude zelf (`cd /workspace/<project> && claude`). `Ctrl-b d` sluit de console, Claude draait door. Een shell zonder tmux start je met `NOTMUX=1 bash`.

## Na een rebuild of herstart

Bij het vervangen van de container stoppen alle tmux-sessies. De gesprekken zelf staan in de home-map en blijven bewaard. Kies in het menu **Verdergaan** of **Kies een eerder gesprek**, of gebruik in een shell `claude --continue` / `claude --resume`.

Met **Remote Control** (`/remote-control` in Claude) volg en stuur je een lopende sessie ook via claude.ai of de app. Met `REMOTE_CONTROL=1` start de container dat zelf, zie hieronder.

## Remote Control bij het starten

Zet in `.env`:

```bash
REMOTE_CONTROL=1
```

en start opnieuw (`docker compose up -d --build claude-code`). De container draait dan `claude remote-control` in tmux-sessie `rc`. In claude.ai/code en de Claude-app staat hij als **claude-code**; van daaruit start je nieuwe gesprekken in de container, ook als er geen browserterminal open is.

- **Eerste keer**: Claude moet ingelogd zijn, en Remote Control vraagt soms om een bevestiging. Open dan de sessie `rc` (in de tabbalk, of `tmux attach -t rc`) en beantwoord de vraag.
- **Stopt het** (geen netwerk, uitgelogd), dan start het na 30 seconden opnieuw. Wat er misging, zie je in sessie `rc`.
- **Instellingen**: `REMOTE_CONTROL_NAME` (naam in de app), `REMOTE_CONTROL_DIR` (map voor nieuwe gesprekken, standaard `/workspace`; Claude kan van daaruit naar elk project) en `REMOTE_CONTROL_ARGS` voor extra opties, bv. `--permission-mode auto`. Alle opties: `claude remote-control --help`.

Gesprekken die je zo vanaf de telefoon start, draaien in `rc` en horen bij `REMOTE_CONTROL_DIR`, niet bij een project in het menu. Voortzetten in de browserterminal gaat met `claude --resume` in die map (🐚 Shell).

## Updaten

Claude Code staat niet in het image maar in de home-map (`~/.local/share/claude`, native installatie). Het werkt zichzelf op de achtergrond bij; een lopend gesprek krijgt de nieuwe versie bij de volgende start. Met de hand: `claude update`. Zet dus geen `DISABLE_AUTOUPDATER` in de compose.

Het image zelf (hulpprogramma's, Playwright) vernieuw je door opnieuw te bouwen:

```bash
docker compose build --pull --no-cache claude-code
docker compose up -d
```

Een herstart van `claude-code` stopt alle lopende Claude-sessies in de container.

## Docker-socket voor claude-code (optioneel)

Wil je dat Claude zelf andere containers kan bekijken of aansturen, bijvoorbeeld om logs te lezen? Haal dan bij `claude-code` in `docker-compose.yml` het commentaar weg bij de socket-mount en `group_add`.

**Let op:** Claude heeft dan in feite root-toegang tot de host.

## In een bestaande compose-stack

Neem de services `claude-code` en `claude-web` over in je eigen `docker-compose.yml`. Zet `build:` op de mappen `claude-code/` en `claude-web/` van deze repo. Wijzigingen in de repo komen dan bij de volgende build vanzelf mee; een losse kopie van de Dockerfile raakt na een tijdje achter.

Wil je extra pakketten in `claude-code`, bijvoorbeeld ffmpeg, geef ze dan mee als build-argument:

```yaml
  claude-code:
    build:
      context: /pad/naar/claude-code-docker/claude-code
      args:
        EXTRA_PACKAGES: "ffmpeg mkvtoolnix"
```

### Browsers voor Claude (Playwright)

Met `WITH_PLAYWRIGHT: "1"` komen Playwright, Chromium, WebKit (de engine van Safari) en de Playwright MCP-server in het image. Het image wordt daardoor ongeveer 1,3 GB groter.

Claude kan dan in elk project websites openen, klikken, formulieren invullen en screenshots maken. Dat kan ook als iPhone, via WebKit.

```yaml
      args:
        WITH_PLAYWRIGHT: "1"
```

Registreer de MCP-server eenmalig voor alle sessies. Dit komt in `~/.claude.json`, dus in de gemounte home-map. Met `--output-dir` schrijft de server zijn snapshots en screenshots niet in je projectmap:

```bash
claude mcp add --scope user playwright -- playwright-mcp --headless --browser chromium --isolated --output-dir /tmp/playwright-mcp
```

Eigen scripts gebruiken `require('playwright')`. `NODE_PATH` wijst naar de globale modules, dus `npm install` is niet nodig.

Moet Claude interne diensten testen? Hang `claude-code` dan ook aan het netwerk van die diensten, bijvoorbeeld je reverse-proxy-netwerk.

Gebruik je profiles en hangen services van elkaar af? Geef dan het profiel mee dat alles omvat, en gebruik `--no-deps` om alleen deze service te vervangen:

```bash
docker compose --profile all build claude-code
docker compose --profile all up -d --no-deps claude-code
```

Heet de werkcontainer bij jou anders dan `claude-code`, geef `claude-web` dan `CLAUDE_CONTAINER=<naam>` mee als environment.

## Beperkingen

- Beide images downloaden de Docker CLI (en `claude-web` ook ttyd) voor **x86_64**. Voor ARM (bv. Raspberry Pi) pas je de download-URL's in beide Dockerfiles aan.
- Het menu toont alleen mappen die een git-repo zijn.
