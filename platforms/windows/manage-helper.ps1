[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Install', 'Uninstall')]
    [string]$Action,
    [string]$RimeUserDir
)

$ErrorActionPreference = 'Stop'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$taskName = 'RimeCloudPinyinAsync-' + $identity.User.Value
$task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue

if ($Action -eq 'Uninstall') {
    if ($task) {
        if ($task.State -eq 'Running') { Stop-ScheduledTask -TaskName $taskName }
        Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
    }
    Write-Output "Removed scheduled task: $taskName"
    return
}

if (-not $RimeUserDir) {
    $weasel = Get-ItemProperty 'HKCU:\Software\Rime\Weasel' -ErrorAction SilentlyContinue
    if ($weasel -and $weasel.RimeUserDir) { $RimeUserDir = $weasel.RimeUserDir }
    else { $RimeUserDir = Join-Path $env:APPDATA 'Rime' }
}
$directory = [IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables($RimeUserDir))
$helper = Join-Path $directory 'cloud_pinyin_async_helper.exe'
if (-not (Test-Path -LiteralPath $helper -PathType Leaf)) {
    throw "Helper does not exist: $helper"
}

if ($task -and $task.State -eq 'Running') { Stop-ScheduledTask -TaskName $taskName }
# Retire an older instance launched directly by the plugin before the task takes over.
$session = [Diagnostics.Process]::GetCurrentProcess().SessionId
foreach ($process in Get-CimInstance Win32_Process -Filter "Name = 'cloud_pinyin_async_helper.exe'") {
    if ($process.SessionId -eq $session -and $process.ExecutablePath -and
        [string]::Equals($process.ExecutablePath, $helper, [StringComparison]::OrdinalIgnoreCase)) {
        Stop-Process -Id $process.ProcessId -Force
    }
}

$actionDefinition = New-ScheduledTaskAction -Execute $helper -Argument ('"' + $directory + '"')
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $identity.Name
$principal = New-ScheduledTaskPrincipal -UserId $identity.Name -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -MultipleInstances IgnoreNew -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
Register-ScheduledTask -TaskName $taskName -Action $actionDefinition -Trigger $trigger `
    -Principal $principal -Settings $settings -Force | Out-Null
Start-ScheduledTask -TaskName $taskName
Write-Output "Started scheduled task: $taskName"
