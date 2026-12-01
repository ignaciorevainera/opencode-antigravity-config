# agent-config

Repo privado con las configuraciones globales y skills de OpenCode y Antigravity,
sin secretos en git. Fuente única: se clona, se sincroniza y listo.

## Estructura

```
agent-config/
├─ skills/                  # 71 skills (fuente única)
├─ opencode/
│  ├─ opencode.example.json # placeholders {env:VAR}
│  ├─ service.example.json  # password {env:OPENCODE_SERVICE_PASSWORD}
│  ├─ cli.json, tui.json, dcp.jsonc, AGENTS.md
│  ├─ agents/ commands/ plugins/
│  └─ package.json, package-lock.json
├─ antigravity/
│  ├─ mcp_config.example.json # placeholders __VAR__
│  ├─ config.json             # sin secretos
│  └─ plugins/                # sin auth.json ni *.gif
├─ .env.example
├─ SECRETS.md
├─ sync.ps1
└─ .gitignore
```

`dsh/skills` no se duplica: `sync.ps1` escribe las skills también en `~/.dsh/skills`.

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

1. Completa `.env.local` (copiado de `.env.example`) con tus keys. `sync.ps1`/`sync.sh` lo leen automáticamente; con `-PersistEnv` las guardan en el perfil de usuario.
   - Si las vars ya existen en el entorno, `.env.local` no las sobrescribe (solo llena vacías). Abre terminal nueva tras `-PersistEnv`.
   - En Windows, `-PersistEnv` (por defecto) persiste las vars y borra `.env.local` al terminar. Para conservarlo: `-DeleteEnvFile:$false`.
   - Configs reales ya existentes (`opencode.json`, `service.json`, `mcp_config.json`) no se regeneran: bórralos si quieres re-aplicar vars.
2. Completa logins OAuth / MCP en OpenCode y Antigravity.
3. En OpenCode: `/reload`.

Nota de seguridad: `SECRETS.md` recomienda no dejar valores en `.env.local` (queda en disco aunque gitignored). Funciona, pero mejor env vars o gestor de contraseñas.

## Qué hace `sync.ps1` / `sync.sh`

- Copia `skills/` a 4 raíces: `~/.agents/skills`, `~/.config/opencode/skills`,
  `~/.dsh/skills` y `~/.gemini/config/skills`.
- OpenCode: si `opencode.json` o `service.json` no existen, los crea desde los
  ejemplos. `cli.json`, `tui.json`, `dcp.jsonc`, `AGENTS.md`, `package*.json`,
  `agents/`, `commands/` y `plugins/` se sincronizan desde el repo.
- Antigravity: si `~/.gemini/config/mcp_config.json` no existe, lo genera desde el
  ejemplo reemplazando `__VAR__` con las variables de entorno. `opencode/AGENTS.md`
  se copia también a `~/.gemini/GEMINI.md` como regla global compartida. `config.json`
  y `plugins/` se sincronizan desde el repo.
- No sobrescribe archivos reales con secretos ni `auth.json`.

## Seguridad

- Nunca commitear `opencode.json`, `service.json`, `mcp_config.json` reales, `.env*`,
  `*.local.*`, `**/auth*.json`, `**/.credentials.yaml` ni bases de datos.
- Los valores van en variables de entorno o en un gestor de contraseñas.
- Detalle completo en `SECRETS.md`.
