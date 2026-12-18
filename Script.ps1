$destino = [Environment]::GetFolderPath('ApplicationData')
$extensionesExe = @('.exe','.com','.bat','.cmd','.msi','.scr','.pif','.vbs','.ps1','.jar','.wsf','.msc')

function Copiar-SiValido {
    param([string]$archivo)
    if ((Get-Item $archivo -Force).PSIsContainer) { return }
    $ext = [System.IO.Path]::GetExtension($archivo)
    if ($ext -in $extensionesExe) { return }
    try {
        Copy-Item -Path $archivo -Destination $destino -Force -ErrorAction Stop
    } catch { }
}

# 1. Copia inicial de lo que ya hay en el Escritorio
$escritorio = [Environment]::GetFolderPath('Desktop')
Get-ChildItem -Path $escritorio -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object { Copiar-SiValido $_.FullName }

# 2. Vigilancia del Escritorio
$watcherDesktop = New-Object System.IO.FileSystemWatcher
$watcherDesktop.Path = $escritorio
$watcherDesktop.IncludeSubdirectories = $true
$watcherDesktop.EnableRaisingEvents = $true

$action = {
    if ($Event.SourceEventArgs.Name -eq 'desktop.ini') { return }
    Copiar-SiValido $Event.SourceEventArgs.FullPath
}
Register-ObjectEvent $watcherDesktop 'Created' -Action $action | Out-Null
Register-ObjectEvent $watcherDesktop 'Renamed' -Action $action | Out-Null   # Captura movimientos/renombrados

# 3. Detección de USB
$query = "SELECT * FROM __InstanceCreationEvent WITHIN 2 WHERE TargetInstance ISA 'Win32_Volume' AND TargetInstance.DriveType=2"
Register-WmiEvent -Query $query -Action {
    $letra = $Event.SourceEventArgs.NewEvent.TargetInstance.DriveLetter
    if (-not $letra) { return }
    $raiz = "$letra\"
    Get-ChildItem -Path $raiz -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object { Copiar-SiValido $_.FullName }
    $watcher = New-Object System.IO.FileSystemWatcher
    $watcher.Path = $raiz
    $watcher.IncludeSubdirectories = $true
    $watcher.EnableRaisingEvents = $true
    Register-ObjectEvent $watcher 'Created' -Action { Copiar-SiValido $Event.SourceEventArgs.FullPath } | Out-Null
    Register-ObjectEvent $watcher 'Renamed' -Action { Copiar-SiValido $Event.SourceEventArgs.FullPath } | Out-Null
} | Out-Null

while ($true) { Start-Sleep -Seconds 10 }