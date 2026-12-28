# Installs Norizon Task Manager as a person would, uses it, installs it again over the open window, and takes it away.
# It changes the PC it runs on, so it is meant for the computers of GitHub: release/test.ps1 -From FOLDER -Out FOLDER
param([string]$From = "build", [string]$Out = "build")
$ErrorActionPreference = "Stop"
# Otherwise a mistake waits for somebody to click it away.
$env:NOICE_QUIET = "1"

$version = (Get-Content "$PSScriptRoot/../version.txt").Trim()
$setup = (Resolve-Path "$From/NorizonTaskManager-Setup.exe").Path
$single = (Resolve-Path "$From/NorizonTaskManager.exe").Path
$folder = "$env:LOCALAPPDATA\Programs\Norizon Task Manager"
$app = "$folder\NorizonTaskManager.exe"
$shortcut = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Norizon Task Manager.lnk"
$settings = "$env:APPDATA\Norizon Task Manager\settings.txt"
$entry = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\{8F0B1D52-6C0E-4B7B-9C39-5A1D2E7F4C16}_is1"
$silent = "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART"

function Check([string]$what, $good) {
  if (-not $good) { throw "FAILED: $what" }
  Write-Host "ok: $what"
}

function Run([string]$file, [string[]]$words) {
  $process = Start-Process $file -ArgumentList $words -PassThru
  if (-not $process.WaitForExit(120000)) { throw "FAILED: $file didn't end" }
  return $process.ExitCode
}

function Open-App([string]$file = $app, [string]$title = "Norizon Task Manager") {
  $process = Start-Process $file -PassThru
  # Keeps its exit code readable after it has ended.
  $null = $process.Handle
  for ($i = 0; $i -lt 100; $i++) {
    $process.Refresh()
    if ($process.HasExited) { throw "FAILED: $title ended with $($process.ExitCode)" }
    if ($process.MainWindowHandle -ne 0) { break }
    Start-Sleep -Milliseconds 100
  }
  Check "the window is called $($process.MainWindowTitle)" ($process.MainWindowTitle -eq $title)
  return $process
}

function Save-Screen([string]$name) {
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  $all = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $picture = New-Object System.Drawing.Bitmap $all.Width, $all.Height
  [System.Drawing.Graphics]::FromImage($picture).CopyFromScreen($all.Location, [System.Drawing.Point]::Empty, $all.Size)
  $picture.Save("$((Resolve-Path $Out).Path)\$name.png")
}

$about = (Get-Item $single).VersionInfo
Check "the single exe says it is $($about.ProductName) $($about.ProductVersion)" ($about.ProductName -eq "Norizon Task Manager" -and $about.ProductVersion -eq $version)

# The single exe works from any folder. This also prints how much it needs.
$said = "$Out/measure.txt"
$process = Start-Process $single -ArgumentList "--measure" -PassThru -RedirectStandardOutput $said
$null = $process.Handle
Check "the single exe closes after measuring" $process.WaitForExit(90000)
Get-Content $said | Write-Host
Check "the single exe measured itself" ($process.ExitCode -eq 0 -and (Get-Item $said).Length -gt 0)

# It works through its new pages with the real programs of this PC, and keeps a history while it is open.
$held = "$((Resolve-Path $Out).Path)\held.txt"
"held" | Set-Content $held
$lock = [System.IO.File]::Open($held, "Open", "Read", "None")
$steps = "$((Resolve-Path $Out).Path)\steps.txt"
@("wait 1500", "click Processes", "click As a tree", "wait 1200", "click Connections", "wait 500", "expect Waits for others",
  "click Files", "click 200,157", "type $held", "click Look", "wait 1500", "expect Held by 1 program", "wait 68000",
  "click History", "wait 2500", "save $((Resolve-Path $Out).Path)\history.png", "expect NorizonTaskManager.exe") | Set-Content $steps
$env:NOICE_SCRIPT = $steps
$process = Start-Process $single -PassThru -RedirectStandardOutput "$Out/steps-said.txt" -RedirectStandardError "$Out/steps-wrong.txt"
$null = $process.Handle
$ended = $process.WaitForExit(150000)
$env:NOICE_SCRIPT = $null
if (-not $ended -or $process.ExitCode -ne 0) { Get-Content "$Out/steps-said.txt", "$Out/steps-wrong.txt" | Select-Object -Last 60 | Write-Host }
Check "it works through its pages" ($ended -and $process.ExitCode -eq 0)
$days = @(Get-ChildItem "$(Split-Path $settings)\history\*.txt")
Check "it wrote its history" ($days.Count -ge 1 -and $days[0].Length -gt 100)

# What an AI assistant can ask it.
$path = $held.Replace("\", "\\")
$answers = @('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}',
  "{`"jsonrpc`":`"2.0`",`"id`":2,`"method`":`"tools/call`",`"params`":{`"name`":`"who_holds`",`"arguments`":{`"path`":`"$path`"}}}",
  '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"history","arguments":{}}}') | & $single --mcp | ForEach-Object { $_ | ConvertFrom-Json }
$lock.Close()
$answers | ForEach-Object { $_ | ConvertTo-Json -Depth 9 -Compress | Write-Host }
Check "an assistant gets its answers" ($answers.Count -eq 3 -and $answers[0].result.serverInfo.version -eq $version)
Check "and hears who holds a file" ($answers[1].result.content[0].text -match "\($PID\) holds 1")
Check "and what was busy" ($answers[2].result.content[0].text -match "NorizonTaskManager.exe")

# An update from the last version that was called Task Radar, while that is open. Its settings and its history come along.
# Measuring has just kept settings under the new name, and those would win.
Remove-Item (Split-Path $settings) -Recurse
$oldSetup = "$((Resolve-Path $Out).Path)\TaskRadar-Setup.exe"
Invoke-WebRequest "https://github.com/kynthesis/NorizonTaskManager/releases/download/v0.1.14/TaskRadar-Setup.exe" -OutFile $oldSetup
Check "this is version 0.1.14" ((Get-FileHash $oldSetup).Hash -eq "9827d3e93b84b0dc70bd7a31c990f33f2b3c620635a5505f7be8cade9ace1208")
$oldFolder = "$env:LOCALAPPDATA\Programs\Task Radar"
$oldFiles = "$env:APPDATA\Task Radar"
$oldShortcut = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Task Radar.lnk"
$desktop = [Environment]::GetFolderPath("Desktop")
Check "Task Radar installs" ((Run $oldSetup ($silent + "/TASKS=desktopicon")) -eq 0)
$process = Open-App "$oldFolder\TaskRadar.exe" "Task Radar"
Start-Sleep -Seconds 2
$null = $process.CloseMainWindow()
Check "Task Radar closes" $process.WaitForExit(10000)
$line = "2026-12-26 10:50`ton`tRun`tMade up`tMade up"
$line | Set-Content "$oldFiles\startup history.txt"
(Get-Content "$oldFiles\settings.txt") -replace "^sort = .*", "sort = 3" | Set-Content "$oldFiles\settings.txt"
Check "it has a setting to bring along" ((Get-Content "$oldFiles\settings.txt") -contains "sort = 3")
$process = Open-App "$oldFolder\TaskRadar.exe" "Task Radar"
$log = "$((Resolve-Path $Out).Path)\rename.txt"
$code = Run $setup ($silent + "/LOG=`"$log`"")
if ($code -ne 0) { Get-Content $log | Write-Host }
Check "the new version installs over Task Radar ($code)" ($code -eq 0)
Check "and closes it first" $process.WaitForExit(5000)
$moved = "$oldFolder\NorizonTaskManager.exe"
Check "the program has only its new name" ((Test-Path $moved) -and -not (Test-Path "$oldFolder\TaskRadar.exe"))
# Windows can finish deleting a shortcut a moment later, when another program still looks at it.
for ($i = 0; $i -lt 20 -and (Test-Path $oldShortcut); $i++) { Start-Sleep -Milliseconds 250 }
Write-Host "Start menu: new $(Test-Path $shortcut), old $(Test-Path $oldShortcut), after $($i * 250) ms"
Check "and so has the Start menu" ((Test-Path $shortcut) -and -not (Test-Path $oldShortcut))
Check "and the desktop" ((Test-Path "$desktop\Norizon Task Manager.lnk") -and -not (Test-Path "$desktop\Task Radar.lnk"))
$listed = @(Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*" | Where-Object { $_.DisplayName -match "Task Radar|Norizon Task Manager" })
Check "Windows lists it once, as $($listed.DisplayName) $($listed.DisplayVersion)" ($listed.Count -eq 1 -and $listed[0].DisplayName -eq "Norizon Task Manager" -and $listed[0].DisplayVersion -eq $version)
$process = Open-App $moved
Start-Sleep -Seconds 2
$null = $process.CloseMainWindow()
Check "it closes well after the update" ($process.WaitForExit(10000) -and $process.ExitCode -eq 0)
Check "it kept the settings of Task Radar" ((Get-Content $settings) -contains "sort = 3")
Check "and its history" ((Get-Content "$(Split-Path $settings)\startup history.txt") -eq $line)
Check "and nothing stays under the old name" (-not (Test-Path $oldFiles))
$null = Run "$oldFolder\unins000.exe" $silent
for ($i = 0; $i -lt 50 -and (Test-Path $oldFolder); $i++) { Start-Sleep -Milliseconds 200 }
Check "it can be uninstalled after the update" (-not (Test-Path $oldFolder) -and -not (Test-Path $entry) -and -not (Test-Path $shortcut) -and -not (Test-Path (Split-Path $settings)))

Check "the installer ends well" ((Run $setup $silent) -eq 0)
Check "the program is there" (Test-Path $app)
Check "the licenses are there" ((Test-Path "$folder\LICENSE.txt") -and (Test-Path "$folder\NOTICES.txt"))
Check "it is in the Start menu" (Test-Path $shortcut)
Check "Windows lists version $version" ((Get-ItemProperty $entry).DisplayVersion -eq $version)

$process = Open-App
Start-Sleep -Seconds 5
Save-Screen "window"
$process.Refresh()
Check "it is still open after 5 seconds" (-not $process.HasExited)

$remover = "$folder\unins000.exe"
$null = Run $remover $silent
Check "it can't be uninstalled while it is open" ((Test-Path $app) -and -not $process.HasExited)

$log = "$((Resolve-Path $Out).Path)\update.txt"
$code = Run $setup ($silent + "/LOG=`"$log`"")
if ($code -ne 0) { Get-Content $log | Write-Host }
Check "a new version installs over the open one ($code)" ($code -eq 0)
Check "and closes it first" $process.WaitForExit(5000)

$process = Open-App
Start-Sleep -Seconds 2
$null = $process.CloseMainWindow()
Check "it closes" $process.WaitForExit(10000)
Check "it closes well" ($process.ExitCode -eq 0)
Check "it kept its settings" (Test-Path $settings)
# As if somebody had switched a startup program.
$history = "$env:APPDATA\Norizon Task Manager\startup history.txt"
"" | Set-Content $history

$null = Run $remover $silent
# The uninstaller deletes itself a moment after it has ended.
for ($i = 0; $i -lt 50 -and (Test-Path $folder); $i++) { Start-Sleep -Milliseconds 200 }
Check "its folder is gone" (-not (Test-Path $folder))
Check "the Start menu forgot it" (-not (Test-Path $shortcut))
Check "Windows forgot it" (-not (Test-Path $entry))
Check "its settings and its history are gone" (-not (Test-Path (Split-Path $settings)))
