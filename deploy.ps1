param(
    [ValidateSet("deploy", "backup", "restore")]
    [string]$Action = "deploy",
    [string]$JarPath = "",
    [string]$BackupFile = "",
    [string]$EnvFile = ".env"
)

$ErrorActionPreference = "Stop"

function Read-DotEnv {
    param([string]$Path)
    if (-not (Test-Path $Path)) {
        throw "Env file not found: $Path. Copy .env.example to .env and fill in your values."
    }
    $vars = @{}
    foreach ($rawLine in Get-Content $Path) {
        $line = $rawLine.Trim()
        if ($line -eq "" -or $line.StartsWith("#")) { continue }
        $idx = $line.IndexOf("=")
        if ($idx -lt 1) { continue }
        $key = $line.Substring(0, $idx).Trim()
        $val = $line.Substring($idx + 1).Trim()
        if (($val.StartsWith('"') -and $val.EndsWith('"')) -or ($val.StartsWith("'") -and $val.EndsWith("'"))) {
            $val = $val.Substring(1, $val.Length - 2)
        }
        $vars[$key] = $val
    }
    return $vars
}

function Get-SshArgs {
    param($Config)
    $argsList = @("-p", $Config.Port, "-o", "StrictHostKeyChecking=accept-new")
    if ($Config.KeyPath -ne "") {
        $argsList += @("-i", $Config.KeyPath)
    }
    return $argsList
}

function Get-ScpArgs {
    param($Config)
    $argsList = @("-P", $Config.Port, "-o", "StrictHostKeyChecking=accept-new")
    if ($Config.KeyPath -ne "") {
        $argsList += @("-i", $Config.KeyPath)
    }
    return $argsList
}

$envMap = Read-DotEnv -Path $EnvFile
$vpsHost = $envMap["VPS_HOST"]
$vpsUser = if ($envMap["VPS_USER"]) { $envMap["VPS_USER"] } else { "root" }
$vpsPort = if ($envMap["VPS_PORT"]) { $envMap["VPS_PORT"] } else { "22" }
$sshKey  = if ($envMap["SSH_KEY_PATH"]) { $envMap["SSH_KEY_PATH"] } else { "" }
$ghRepo  = if ($envMap["GH_REPO"]) { $envMap["GH_REPO"] } else { "lublyanka/sun_tan_bot" }

if (-not $vpsHost -or $vpsHost -eq "your.vps.ip.or.domain") {
    throw "Set VPS_HOST in $EnvFile before running deploy.ps1."
}

$sshConfig = @{
    Host = $vpsHost
    User = $vpsUser
    Port = $vpsPort
    KeyPath = $sshKey
}
$target = "$($sshConfig.User)@$($sshConfig.Host)"
$sshArgs = Get-SshArgs -Config $sshConfig
$scpArgs = Get-ScpArgs -Config $sshConfig

if ($Action -eq "backup") {
    Write-Host "==> Creating SQLite backup on $target..."
    $remoteFile = & ssh @sshArgs $target "/opt/suntan-bot/backup-db.sh"
    if ($LASTEXITCODE -ne 0) { throw "Remote backup failed." }
    $remoteFile = $remoteFile.Trim()

    $localDir = Join-Path $PSScriptRoot "backups"
    New-Item -ItemType Directory -Force -Path $localDir | Out-Null
    $localFile = Join-Path $localDir (Split-Path $remoteFile -Leaf)

    Write-Host "==> Downloading backup to $localFile..."
    & scp @scpArgs "${target}:${remoteFile}" $localFile
    if ($LASTEXITCODE -ne 0) { throw "SCP download failed." }
    Write-Host "==> Backup saved locally: $localFile"
    exit 0
}

if ($Action -eq "restore") {
    if (-not $BackupFile -or -not (Test-Path $BackupFile)) {
        throw "Provide a valid -BackupFile path for -Action restore."
    }
    $remoteTmp = "/tmp/suntan-restore.db"
    Write-Host "==> Uploading $BackupFile to $target..."
    & scp @scpArgs $BackupFile "${target}:${remoteTmp}"
    if ($LASTEXITCODE -ne 0) { throw "SCP upload failed." }

    Write-Host "==> Restoring database on $target..."
    & ssh @sshArgs $target "chmod 600 $remoteTmp && /opt/suntan-bot/restore-db.sh $remoteTmp; rm -f $remoteTmp"
    if ($LASTEXITCODE -ne 0) { throw "Remote restore failed." }
    exit 0
}

# --- Action: deploy ---
$botToken = $envMap["BOT_TOKEN"]
if (-not $botToken -or $botToken -eq "replace-with-your-telegram-bot-token") {
    throw "Set BOT_TOKEN in $EnvFile before deploying."
}
$dbUrl = if ($envMap["ENV_DB_URL"]) { $envMap["ENV_DB_URL"] } else { "jdbc:sqlite:/opt/suntan-bot/data/suntan.db" }
$javaOpts = if ($envMap["JAVA_OPTS"]) { $envMap["JAVA_OPTS"] } else { "-Xms64m -Xmx128m -XX:+UseSerialGC -XX:MaxMetaspaceSize=128m -XX:+ExitOnOutOfMemoryError" }

$tempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("suntan-deploy-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $tempDir | Out-Null

try {
    $resolvedJar = $JarPath
    if (-not $resolvedJar) {
        $gh = (Get-Command gh -ErrorAction SilentlyContinue).Source
        if (-not $gh -and (Test-Path "C:\Program Files\GitHub CLI\gh.exe")) {
            $gh = "C:\Program Files\GitHub CLI\gh.exe"
        }
        if (-not $gh) {
            throw "Provide -JarPath or install GitHub CLI (gh) to download the sun-tan-bot-jar artifact."
        }
        Write-Host "==> Downloading latest sun-tan-bot-jar artifact from $ghRepo..."
        & $gh run download -R $ghRepo -n sun-tan-bot-jar -D $tempDir
        if ($LASTEXITCODE -ne 0) { throw "Failed to download artifact from GitHub Actions." }
        $resolvedJar = Join-Path $tempDir "sun_tan_bot-1.0-SNAPSHOT.jar"
    }

    if (-not (Test-Path $resolvedJar)) {
        throw "JAR file not found: $resolvedJar"
    }

    # Write bot.env with LF line endings for systemd
    $botEnvPath = Join-Path $tempDir "bot.env"
    $botEnvContent = @(
        "token=$botToken",
        "ENV_DB_URL=$dbUrl",
        "JAVA_OPTS=$javaOpts"
    ) -join "`n"
    [System.IO.File]::WriteAllText($botEnvPath, $botEnvContent + "`n", (New-Object System.Text.UTF8Encoding($false)))

    Write-Host "==> Preparing staging directory on $target..."
    & ssh @sshArgs $target "rm -rf /tmp/suntan-deploy && mkdir -p /tmp/suntan-deploy"
    if ($LASTEXITCODE -ne 0) { throw "Failed to prepare staging directory." }

    Write-Host "==> Uploading JAR, env, and scripts..."
    $setupSh = Join-Path $PSScriptRoot "deploy\setup.sh"
    $backupSh = Join-Path $PSScriptRoot "deploy\backup-db.sh"
    $restoreSh = Join-Path $PSScriptRoot "deploy\restore-db.sh"

    & scp @scpArgs $resolvedJar "${target}:/tmp/suntan-deploy/app.jar"
    if ($LASTEXITCODE -ne 0) { throw "Failed to upload JAR." }
    & scp @scpArgs $botEnvPath $setupSh $backupSh $restoreSh "${target}:/tmp/suntan-deploy/"
    if ($LASTEXITCODE -ne 0) { throw "Failed to upload deploy scripts/env." }

    Write-Host "==> Running setup.sh on $target..."
    & ssh @sshArgs $target "sed -i 's/\r$//' /tmp/suntan-deploy/*.sh /tmp/suntan-deploy/bot.env && bash /tmp/suntan-deploy/setup.sh; rc=`$?; rm -rf /tmp/suntan-deploy; exit `$rc"
    if ($LASTEXITCODE -ne 0) { throw "Remote setup failed." }

    Write-Host "==> Deployment complete!"
}
finally {
    if (Test-Path $tempDir) {
        Remove-Item -Recurse -Force $tempDir
    }
}
