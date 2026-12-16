# Sync agent-config into local agent roots.
# Usage: . .\sync.ps1 [-DryRun] [-PersistEnv] [-InstallDeps] [-HomeDir <path>]
[CmdletBinding()]
param(
    [switch]$DryRun,
    [switch]$PersistEnv = $true,
    [switch]$InstallDeps = $true,
    [switch]$DeleteEnvFile = $true,
    [string]$HomeDir = $env:USERPROFILE
)

if ($DryRun) { $WhatIfPreference = $true }

$ErrorActionPreference = 'Stop'
$Repo = $PSScriptRoot

$envFile = "$Repo\.env.local"
if (Test-Path $envFile) {
    Get-Content $envFile | ForEach-Object {
        $line = $_.Trim()
        if ($line -and -not $line.StartsWith('#') -and $line -match '^([^=]+)=(.*)$') {
            $k = $matches[1].Trim()
            $v = $matches[2].Trim().Trim('"').Trim("'")
            if (-not [Environment]::GetEnvironmentVariable($k)) {
                [Environment]::SetEnvironmentVariable($k, $v, 'Process')
            }
            if ($PersistEnv -and -not $DryRun) {
                [Environment]::SetEnvironmentVariable($k, $v, 'User')
            }
        }
    }
    if ($DeleteEnvFile -and $PersistEnv -and -not $DryRun -and (Test-Path $envFile)) {
        Remove-Item $envFile -Force
        Write-Host "Eliminado $envFile tras cargar las variables (PersistEnv)."
    }
}

function Sync-Dir {
    param([string]$Source, [string]$Destination)
    if (-not (Test-Path $Source)) { return }
    if ($DryRun) {
        Write-Host "[dry-run] sync $Source -> $Destination"
        return
    }
    New-Item -ItemType Directory -Force -Path $Destination | Out-Null
    $manifest = Join-Path $Destination '.synced-manifest'
    $ignoreFile = "$Repo\.syncignore"
    $ignore = @()
    if (Test-Path $ignoreFile) {
        $ignore = @(Get-Content $ignoreFile | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') })
    }
    $previous = @()
    if (Test-Path $manifest) { $previous = @(Get-Content $manifest | Where-Object { $_ }) }
    $items = @(Get-ChildItem $Source -Force)
    $names = @($items | ForEach-Object { $_.Name })
    foreach ($item in $items) {
        if ($ignore -contains $item.Name) { continue }
        if ($item.PSIsContainer) {
            robocopy $item.FullName (Join-Path $Destination $item.Name) /MIR /XD node_modules .git /XF auth.json *.gif /NFL /NDL /NJH /NJS /NP /R:1 /W:1 | Out-Null
            if ($LASTEXITCODE -ge 8) {
                throw "robocopy falló ($LASTEXITCODE): $($item.FullName)"
            }
        } else {
            Copy-Item $item.FullName (Join-Path $Destination $item.Name) -Force
        }
    }
    foreach ($old in $previous) {
        if (($names -notcontains $old) -and ($ignore -notcontains $old)) {
            $target = Join-Path $Destination $old
            if (Test-Path $target) { Remove-Item $target -Recurse -Force }
        }
    }
    Set-Content -Path $manifest -Value ($names | Where-Object { $ignore -notcontains $_ })
}

# 1. Skills -> 7 roots
$skillRoots = @(
    "$HomeDir\.agents\skills",
    "$HomeDir\.config\opencode\skills",
    "$HomeDir\.dsh\skills",
    "$HomeDir\.gemini\config\skills",
    "$HomeDir\.gemini\antigravity\skills",
    "$HomeDir\.gemini\antigravity-cli\skills",
    "$HomeDir\.claude\skills"
)
foreach ($root in $skillRoots) {
    Sync-Dir "$Repo\skills" $root
}

# 2. OpenCode
$oc = "$HomeDir\.config\opencode"
New-Item -ItemType Directory -Force -Path $oc | Out-Null

$ocVars = 'CONTEXT7_API_KEY', 'TESTSPRITE_API_KEY', 'OPENCODE_SERVICE_PASSWORD', 'NEON_TOKEN', 'UNSLOTH_TOKEN'
$ocMissing = @($ocVars | Where-Object { -not [Environment]::GetEnvironmentVariable($_) })
if ($ocMissing.Count -gt 0) {
    Write-Warning "OpenCode: faltan vars ($($ocMissing -join ', ')); los placeholders quedarán vacíos."
}

# Secret-bearing configs: only seed when missing, never overwrite.
if (-not (Test-Path "$oc\opencode.json")) {
    $ocJson = (Get-Content "$Repo\opencode\opencode.example.json" -Raw).Replace('__BROWSE_BIN__', "$HomeDir\.local\bin\browse.exe".Replace('\', '\\'))
    if ($DryRun) {
        Write-Host "[dry-run] generaría $oc\opencode.json"
    } else {
        [System.IO.File]::WriteAllText("$oc\opencode.json", $ocJson, (New-Object System.Text.UTF8Encoding($false)))
    }
}
if (-not (Test-Path "$oc\service.json")) {
    Copy-Item "$Repo\opencode\service.example.json" "$oc\service.json" -Force
}

# Non-secret configs: repo is source of truth.
foreach ($f in 'cli.json', 'tui.json', 'dcp.jsonc', 'AGENTS.md', 'package.json', 'package-lock.json') {
    $src = "$Repo\opencode\$f"
    if (Test-Path $src) { Copy-Item $src "$oc\$f" -Force }
}
Sync-Dir "$Repo\opencode\agents" "$oc\agents"
Sync-Dir "$Repo\opencode\agents" "$HomeDir\.claude\agents"
Sync-Dir "$Repo\opencode\commands" "$oc\commands"
Sync-Dir "$Repo\opencode\plugins" "$oc\plugins"

# 3. Antigravity (Gemini config root)
$ag = "$HomeDir\.gemini\config"
New-Item -ItemType Directory -Force -Path $ag | Out-Null

if (Test-Path "$Repo\opencode\AGENTS.md") {
    Copy-Item "$Repo\opencode\AGENTS.md" "$HomeDir\.gemini\GEMINI.md" -Force
}

if (Test-Path "$Repo\antigravity\config.json") {
    Copy-Item "$Repo\antigravity\config.json" "$ag\config.json" -Force
}

$mcpExample = "$Repo\antigravity\mcp_config.example.json"
if (-not (Test-Path "$ag\mcp_config.json") -and (Test-Path $mcpExample)) {
$agVars = 'CONTEXT7_API_KEY', 'TESTSPRITE_API_KEY', 'SUPERMEMORY_TOKEN', 'NOTION_TOKEN', 'INVGATE_TOKEN', 'NEON_TOKEN', 'UNSLOTH_TOKEN'
    $missing = @($agVars | Where-Object { -not [Environment]::GetEnvironmentVariable($_) })
    if ($missing.Count -gt 0) {
        Write-Warning "Antigravity: faltan vars ($($missing -join ', ')); sus placeholders quedarán sin reemplazar en mcp_config.json."
    }
    $json = Get-Content $mcpExample -Raw
    foreach ($v in $agVars) {
        $val = [Environment]::GetEnvironmentVariable($v)
        if ($val) {
            $json = $json.Replace("__${v}__", $val)
        }
    }
    if ($DryRun) {
        Write-Host "[dry-run] generaría $ag\mcp_config.json"
    } else {
        [System.IO.File]::WriteAllText("$ag\mcp_config.json", $json, (New-Object System.Text.UTF8Encoding($false)))
        Write-Host "Generado $ag\mcp_config.json"
    }
}

# Gemini CLI settings: seed only when missing; ${VAR} templates expand at runtime.
$gsExample = "$Repo\antigravity\gemini-settings.example.json"
if (-not (Test-Path "$HomeDir\.gemini\settings.json") -and (Test-Path $gsExample)) {
    if ($DryRun) {
        Write-Host "[dry-run] generaría $HomeDir\.gemini\settings.json"
    } else {
        Copy-Item $gsExample "$HomeDir\.gemini\settings.json" -Force
        Write-Host "Generado $HomeDir\.gemini\settings.json"
    }
}

Sync-Dir "$Repo\antigravity\plugins" "$ag\plugins"

if ($InstallDeps) {
    if ($DryRun) {
        Write-Host "[dry-run] npm --prefix $oc install"
    } else {
        npm --prefix $oc install
        if ($LASTEXITCODE -ne 0) { throw "npm install falló ($LASTEXITCODE)" }
    }
    Get-ChildItem "$HomeDir\.gemini\config\plugins" -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        if (Test-Path (Join-Path $_.FullName 'package.json')) {
            if ($DryRun) {
                Write-Host "[dry-run] npm --prefix $($_.FullName) install"
            } else {
                npm --prefix $_.FullName install
                if ($LASTEXITCODE -ne 0) { throw "npm install falló ($LASTEXITCODE): $($_.FullName)" }
            }
        }
    }
}

Write-Host "Sync completado."
