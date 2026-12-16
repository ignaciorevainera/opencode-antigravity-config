# agent-config

Repo privado con las configuraciones globales y skills de OpenCode, Antigravity y Claude Code,
sin secretos en git. Fuente única: se clona, se sincroniza y listo.

## Estructura

```
agent-config/
├─ skills/                  # 112 skills (fuente única)
├─ opencode/
│  ├─ opencode.example.json # placeholders {env:VAR}
│  ├─ service.example.json  # password {env:OPENCODE_SERVICE_PASSWORD}
│  ├─ cli.json, tui.json, dcp.jsonc, AGENTS.md
│  ├─ agents/ commands/ plugins/
│  └─ package.json, package-lock.json
├─ antigravity/
│  ├─ mcp_config.example.json # placeholders __VAR__
│  ├─ gemini-settings.example.json # templates ${VAR} (Gemini CLI)
│  ├─ config.json             # sin secretos (incluye userSettings)
│  └─ plugins/                # sin auth.json ni *.gif
├─ .env.example
├─ SECRETS.md
├─ install.sh                # wrapper macOS/Linux (preflight + sync.sh + npm)
├─ sync.ps1, sync.sh
└─ .gitignore
```

`skills/` no se duplica por herramienta: el sync escribe las mismas skills en 7 raíces (ver «Qué hace sync»).

## Requisitos previos

- Git, Node.js + npm (las deps de OpenCode y varios MCP corren con `npx`).
- `rsync` en Linux/macOS (opcional: sin él, `sync.sh` usa `cp`).
- Binario `browse` nativo del SO en `~/.local/bin/browse` (`.exe` en Windows); en Apple Silicon, build arm64.
- Opcional: Unsloth Studio local en `127.0.0.1:8888` (MCP `unsloth-studio`); sin él, ese server queda deshabilitado/falla al conectar.
- Opcional: CLI de Neon (`npm i -g neon`) para las skills `neon*`.

## Instalación

Clona donde quieras: los scripts usan su propia ubicación y `$HOME`/`%USERPROFILE%`, no una ruta fija.

```powershell
git clone https://github.com/ignaciorevainera/opencode-antigravity-config.git
cd opencode-antigravity-config
Copy-Item .env.example .env.local
# completa las keys en .env.local
. .\sync.ps1   # persiste env e instala deps por defecto; Linux/macOS/WSL: ./sync.sh
# Las dependencias de plugins (package.json) se instalan automáticamente.
```

En macOS/Linux también podés usar el wrapper `./install.sh` (preflight + sync + `npm install`; flags `--dry-run`, `--no-deps`, `--home <path>`).

1. Completa `.env.local` (copiado de `.env.example`) con tus keys. `sync.ps1`/`sync.sh` lo leen automáticamente; con `-PersistEnv` las guardan en el perfil de usuario.
   - Si las vars ya existen en el entorno, `.env.local` no las sobrescribe (solo llena vacías). Abre terminal nueva tras `-PersistEnv`.
   - En Windows, `-PersistEnv` (por defecto) persiste las vars y borra `.env.local` al terminar. Para conservarlo: `-DeleteEnvFile:$false`.
   - Configs reales ya existentes (`opencode.json`, `service.json`, `mcp_config.json`) no se regeneran: bórralos si quieres re-aplicar vars.
2. Completa logins OAuth / MCP en OpenCode y Antigravity.
3. En OpenCode: `/reload`.

macOS (Apple Silicon):

- Persistencia: para runtime exportá las vars en `~/.zshrc`; las apps GUI no heredan el shell: `launchctl setenv VAR valor` y reabrir la app.
- Rutas: mismo layout (`~/.config/opencode`, `~/.gemini/...`), binarios nativos arm64 donde aplique (ej. `browse`).

Nota de seguridad: `SECRETS.md` recomienda no dejar valores en `.env.local` (queda en disco aunque gitignored). Funciona, pero mejor env vars o gestor de contraseñas.

## Qué hace `sync.ps1` / `sync.sh`

- Copia `skills/` a 7 raíces: `~/.agents/skills`, `~/.config/opencode/skills`,
  `~/.dsh/skills`, `~/.gemini/config/skills`, `~/.gemini/antigravity/skills`,
  `~/.gemini/antigravity-cli/skills` y `~/.claude/skills`. Los `agents/` de OpenCode
  se copian también a `~/.claude/agents`.
- OpenCode: si `opencode.json` o `service.json` no existen, los crea desde los
  ejemplos. `cli.json`, `tui.json`, `dcp.jsonc`, `AGENTS.md`, `package*.json`,
  `agents/`, `commands/` y `plugins/` se sincronizan desde el repo.
- Antigravity: si `~/.gemini/config/mcp_config.json` no existe, lo genera desde el
  ejemplo reemplazando `__VAR__` con las variables de entorno. Si
  `~/.gemini/settings.json` (Gemini CLI) no existe, lo siembra desde
  `antigravity/gemini-settings.example.json` (templates `${VAR}` que expande la CLI).
  `opencode/AGENTS.md` se copia también a `~/.gemini/GEMINI.md`. `config.json`
  (incluye `userSettings` versionados) y `plugins/` se sincronizan desde el repo:
  ojo, sobrescribe el `config.json` local; claves por máquina (sidecars, projectIds)
  no están en el repo y se pierden al sincronizar.
- No sobrescribe archivos reales con secretos ni `auth.json`.

## No se migra (rehacer en cada máquina)

- OAuth/logins: `**/auth*.json`, `~/.mcp-auth/`, `~/.dsh/.credentials.yaml`, login de Claude Code.
- Estado de apps: conversaciones/`brain`/`knowledge` de `~/.gemini/antigravity{,-cli,-ide}`,
  estado Electron de OpenCode desktop, sesiones/storages/logs.
- Perfiles `.dsh/profiles/*` (Cordis), `~/.omo` (oh-my-opencode, no referenciado en la config),
  `~/.copilot`, extensiones de VS Code.
- Junctions de Skillshare en raíces de skills: en la máquina nueva el sync crea directorios
  reales. Si se instala Skillshare, apuntar sus sources a `skills/` de este repo, no copiar junctions.

## Seguridad

- Nunca commitear `opencode.json`, `service.json`, `mcp_config.json` reales, `~/.gemini/settings.json` real, `.env*`,
  `*.local.*`, `**/auth*.json`, `**/.credentials.yaml` ni bases de datos.
- Los valores van en variables de entorno o en un gestor de contraseñas.
- Detalle completo en `SECRETS.md`.
