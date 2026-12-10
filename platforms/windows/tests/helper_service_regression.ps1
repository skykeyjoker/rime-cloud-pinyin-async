$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ('rime service test ' + [guid]::NewGuid().ToString('N'))
$manager = Join-Path $PSScriptRoot '..\manage-helper.ps1'
$helper = Join-Path $PSScriptRoot '..\dist\cloud_pinyin_async_helper.exe'
New-Item -ItemType Directory -Path $root | Out-Null
try {
    Copy-Item -LiteralPath $helper -Destination $root
    & $manager -Action Install -RimeUserDir $root
    $heartbeat = Join-Path $root 'cloud_pinyin_async.heartbeat'
    $deadline = [DateTime]::UtcNow.AddSeconds(20)
    while (-not (Test-Path -LiteralPath $heartbeat) -and [DateTime]::UtcNow -lt $deadline) {
        Start-Sleep -Milliseconds 200
    }
    if (-not (Test-Path -LiteralPath $heartbeat)) { throw 'Scheduled helper did not start.' }
    & $manager -Action Uninstall
    $deadline = [DateTime]::UtcNow.AddSeconds(10)
    do {
        $running = @(Get-CimInstance Win32_Process -Filter "Name = 'cloud_pinyin_async_helper.exe'" |
            Where-Object { $_.ExecutablePath -eq (Join-Path $root 'cloud_pinyin_async_helper.exe') })
        if ($running.Count -eq 0) { break }
        Start-Sleep -Milliseconds 200
    } while ([DateTime]::UtcNow -lt $deadline)
    if ($running.Count -ne 0) { throw 'Scheduled helper survived uninstall.' }
    Write-Output 'Windows helper service regression: PASS'
} finally {
    & $manager -Action Uninstall
    Remove-Item -LiteralPath $root -Recurse -Force
}
