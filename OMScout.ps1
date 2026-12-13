# OMScout - personal Windows toolbox. Put logo.png next to this file.
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

$AppName = 'OMScout'
$Root = $PSScriptRoot
if (!$Root) {   # launched with irm ... | iex
  $Root = Join-Path $env:LOCALAPPDATA 'OMScout'
  New-Item $Root -ItemType Directory -Force | Out-Null
}
$TargetFile = Join-Path $Root 'targets.json'

# Edit this list. Find IDs with: winget search <name>
$Apps = [ordered]@{
  'Google Chrome'='Google.Chrome'; 'Firefox'='Mozilla.Firefox'; '7-Zip'='7zip.7zip'
  'VLC'='VideoLAN.VLC'; 'Notepad++'='Notepad++.Notepad++'; 'VS Code'='Microsoft.VisualStudioCode'
  'Discord'='Discord.Discord'; 'Steam'='Valve.Steam'
}

function Run-Task($code) {   # runs in its own window so the app doesn't freeze
  $b = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($code))
  Start-Process powershell -ArgumentList '-NoProfile','-NoExit','-EncodedCommand',$b
}
function Confirm($text) { [Windows.Forms.MessageBox]::Show($text,$AppName,'YesNo','Question') -eq 'Yes' }
function New-Tab($title) {
  $t = New-Object Windows.Forms.TabPage -Property @{Text=$title; BackColor='White'}
  $tabs.TabPages.Add($t); $t
}
function Add-Button($parent,$text,$x,$y,$action) {
  $b = New-Object Windows.Forms.Button -Property @{Text=$text; Left=$x; Top=$y; Width=250; Height=36}
  $b.Add_Click($action); $parent.Controls.Add($b)
}

$form = New-Object Windows.Forms.Form -Property @{Text=$AppName; Width=720; Height=600; StartPosition='CenterScreen'; Font='Segoe UI, 10'}
$tabs = New-Object Windows.Forms.TabControl -Property @{Dock='Fill'}
$head = New-Object Windows.Forms.Panel -Property @{Dock='Top'; Height=70}
$title = New-Object Windows.Forms.Label -Property @{Text=$AppName; Left=80; Top=18; AutoSize=$true; Font='Segoe UI Semibold, 18'}
$head.Controls.Add($title)
$logo = Join-Path $Root 'logo.png'
if (Test-Path $logo) {
  $head.Controls.Add((New-Object Windows.Forms.PictureBox -Property @{Left=12; Top=8; Width=56; Height=56; SizeMode='Zoom'; Image=[Drawing.Image]::FromFile($logo)}))
}
$form.Controls.AddRange(@($tabs,$head))

# Apps
$t = New-Tab 'Apps'
$list = New-Object Windows.Forms.CheckedListBox -Property @{Left=20; Top=20; Width=350; Height=300; CheckOnClick=$true}
$Apps.Keys | ForEach-Object { [void]$list.Items.Add($_) }
$t.Controls.Add($list)
Add-Button $t 'Install selected apps' 400 20 {
  $cmd = foreach ($n in $list.CheckedItems) { "winget install -e --id '$($Apps[$n])' --accept-source-agreements --accept-package-agreements" }
  if ($cmd) { Run-Task ($cmd -join "`n") }
}

# Debloat and privacy
$t = New-Tab 'Debloat'
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion'
Add-Button $t 'Create restore point (do this first)' 20 20 { Run-Task "Enable-ComputerRestore -Drive `$env:SystemDrive; Checkpoint-Computer -Description 'OMScout' -RestorePointType MODIFY_SETTINGS" }
Add-Button $t 'Apply privacy tweaks' 20 70 {
  if (Confirm 'Turn off ad ID, Start suggestions and web search in Start, limit diagnostic data, and show file extensions?') {
    Run-Task @"
function Set-V(`$p,`$n,`$v){ if(!(Test-Path `$p)){New-Item `$p -Force|Out-Null}; Set-ItemProperty `$p `$n `$v -Type DWord }
Set-V '$adv\AdvertisingInfo' Enabled 0
Set-V '$adv\ContentDeliveryManager' SystemPaneSuggestionsEnabled 0
Set-V '$adv\Explorer\Advanced' HideFileExt 0
Set-V 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' DisableSearchBoxSuggestions 1
Set-V 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' AllowTelemetry 1
'Done. Sign out and back in.'
"@ }
}
Add-Button $t 'Undo privacy tweaks' 20 120 {
  Run-Task @"
Set-ItemProperty '$adv\AdvertisingInfo' Enabled 1
Set-ItemProperty '$adv\ContentDeliveryManager' SystemPaneSuggestionsEnabled 1
Set-ItemProperty '$adv\Explorer\Advanced' HideFileExt 1
Remove-ItemProperty 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' DisableSearchBoxSuggestions -ErrorAction SilentlyContinue
Remove-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' AllowTelemetry -ErrorAction SilentlyContinue
'Undone. Sign out and back in.'
"@
}
Add-Button $t 'Remove preinstalled extras' 20 170 {
  if (Confirm 'Remove News, Get Help, Tips, Solitaire, Feedback Hub and Clipchamp? Reinstall them from the Store if needed.') {
    Run-Task "'BingNews','GetHelp','Getstarted','MicrosoftSolitaireCollection','WindowsFeedbackHub','Clipchamp' | ForEach-Object { Get-AppxPackage `"*`$_*`" | Remove-AppxPackage }; 'Done'"
  }
}

# Windows Update
$t = New-Tab 'Updates'
$wu = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
Add-Button $t 'Pause updates for 7 days' 20 20 {
  Run-Task @"
`$a=(Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'); `$z=(Get-Date).AddDays(7).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
'PauseUpdatesStartTime','PauseFeatureUpdatesStartTime','PauseQualityUpdatesStartTime' | ForEach-Object { Set-ItemProperty '$wu' `$_ `$a }
'PauseUpdatesExpiryTime','PauseFeatureUpdatesEndTime','PauseQualityUpdatesEndTime' | ForEach-Object { Set-ItemProperty '$wu' `$_ `$z }
'Paused for 7 days.'
"@
}
Add-Button $t 'Resume updates' 20 70 {
  Run-Task "'PauseUpdatesStartTime','PauseFeatureUpdatesStartTime','PauseQualityUpdatesStartTime','PauseUpdatesExpiryTime','PauseFeatureUpdatesEndTime','PauseQualityUpdatesEndTime' | ForEach-Object { Remove-ItemProperty '$wu' `$_ -ErrorAction SilentlyContinue }; 'Resumed.'"
}
Add-Button $t 'Open Windows Update' 20 120 { Start-Process 'ms-settings:windowsupdate' }

# Repair and cleanup
$t = New-Tab 'Repair'
Add-Button $t 'Repair system files (DISM + SFC)' 20 20 { Run-Task 'DISM /Online /Cleanup-Image /RestoreHealth; sfc /scannow' }
Add-Button $t 'Delete temporary files' 20 70 {
  if (Confirm 'Delete files in your temp folder? Close other programs first.') {
    Run-Task 'Get-ChildItem $env:TEMP -Force | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue; "Done"'
  }
}
Add-Button $t 'Flush DNS cache' 20 120 { Run-Task 'ipconfig /flushdns' }

# Laptop score
$t = New-Tab 'Laptop score'
$targets = [ordered]@{ 'CPU threads'=8; 'RAM (GB)'=16; 'Storage (GB)'=512; 'Screen width (px)'=1920; 'Battery health (%)'=80 }
if (Test-Path $TargetFile) {
  $saved = Get-Content $TargetFile -Raw | ConvertFrom-Json
  foreach ($k in @($targets.Keys)) { if ($null -ne $saved.$k) { $targets[$k] = $saved.$k } }
}
$boxes = @{}; $y = 14
foreach ($k in $targets.Keys) {
  $t.Controls.Add((New-Object Windows.Forms.Label -Property @{Text="My target: $k"; Left=20; Top=($y+3); Width=200}))
  $boxes[$k] = New-Object Windows.Forms.TextBox -Property @{Text="$($targets[$k])"; Left=225; Top=$y; Width=80}
  $t.Controls.Add($boxes[$k]); $y += 30
}
$info = New-Object Windows.Forms.Label -Property @{Left=20; Top=170; Width=650; Height=40}
$grid = New-Object Windows.Forms.DataGridView -Property @{Left=20; Top=215; Width=650; Height=190; ReadOnly=$true; AllowUserToAddRows=$false; RowHeadersVisible=$false; AutoSizeColumnsMode='Fill'; BackgroundColor='White'}
'Spec','This laptop','My target','Result' | ForEach-Object { [void]$grid.Columns.Add($_,$_) }
$total = New-Object Windows.Forms.Label -Property @{Left=20; Top=415; Width=650; Height=30; Font='Segoe UI Semibold, 13'}
$t.Controls.AddRange(@($info,$grid,$total))

function Get-Battery {
  $f = Join-Path $env:TEMP 'omscout-battery.xml'
  Remove-Item $f -ErrorAction SilentlyContinue
  powercfg /batteryreport /xml /output $f | Out-Null
  if (!(Test-Path $f)) { return $null }
  $b = @(([xml](Get-Content $f -Raw)).BatteryReport.Batteries.Battery)[0]
  if ([double]$b.DesignCapacity -gt 0) { [math]::Round(100 * [double]$b.FullChargeCapacity / [double]$b.DesignCapacity) }
}

Add-Button $t 'Check this laptop' 370 40 {
  $cpu = @(Get-CimInstance Win32_Processor)[0]
  $gpu = @(Get-CimInstance Win32_VideoController)
  $disks = @(Get-PhysicalDisk | Where-Object BusType -ne 'USB')
  $have = @{
    'CPU threads' = $cpu.NumberOfLogicalProcessors
    'RAM (GB)' = [math]::Round((Get-CimInstance Win32_PhysicalMemory | Measure-Object Capacity -Sum).Sum / 1GB)
    'Storage (GB)' = [math]::Round(($disks | Measure-Object Size -Sum).Sum / 1e9)
    'Screen width (px)' = ($gpu | Measure-Object CurrentHorizontalResolution -Maximum).Maximum
    'Battery health (%)' = Get-Battery
  }
  $info.Text = "CPU: $($cpu.Name)`nGPU: $($gpu.Name -join ', ')   Disk type: $($disks.MediaType -join ', ')"
  $grid.Rows.Clear(); $points = 0; $max = 0; $save = @{}
  foreach ($k in $targets.Keys) {
    $want = 0.0
    if (![double]::TryParse($boxes[$k].Text, [ref]$want) -or $want -le 0) { continue }
    $save[$k] = $want; $v = $have[$k]
    if (!$v) { $res='Unknown'; $color='LightGray' }
    else {
      $max += 2
      if ($v -ge $want) { $res='Green'; $color='LightGreen'; $points += 2 }
      elseif ($v -ge 0.75*$want) { $res='Yellow'; $color='Khaki'; $points += 1 }
      else { $res='Red'; $color='LightCoral' }
    }
    $i = $grid.Rows.Add($k, "$v", "$want", $res)
    $grid.Rows[$i].Cells[3].Style.BackColor = [Drawing.Color]::FromName($color)
  }
  $save | ConvertTo-Json | Set-Content $TargetFile
  if ($max) { $total.Text = "Score: $([math]::Round(100*$points/$max))/100" }
}

[void]$form.ShowDialog()
