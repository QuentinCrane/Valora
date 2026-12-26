param(
  [Parameter(Mandatory=$true)][string]$Serial,
  [Parameter(Mandatory=$true)][string]$Before,
  [Parameter(Mandatory=$true)][string]$After,
  [Parameter(Mandatory=$true)][string]$OutFile,
  [ValidateSet('before','after')][string[]]$Order = @('before','after','after','before'),
  [string]$Package = 'com.valora.assets.issue13bench'
)
$ErrorActionPreference='Stop'
if($Package -notin @('com.valora.assets.issue13bench','com.valora.assets.issue13preview')) {throw 'Refusing to operate on a non-test package.'}
$adb=(Get-Command adb -ErrorAction Stop).Source
$sdk=Split-Path (Split-Path $adb); $aapt=Get-ChildItem (Join-Path $sdk 'build-tools') -Filter aapt.exe -Recurse |Sort-Object FullName -Descending|Select-Object -First 1
if(!$aapt){throw 'Android SDK build-tools are required to verify the APK identity before installing.'}
foreach($p in @($Before,$After)){
  $metadata=(& $aapt.FullName dump badging $p) -join "\n"
  if($metadata -notlike "*package: name='$Package'*"){throw "Wrong package identity: $p"}
}
if(((& $adb -s $Serial get-state 2>$null) -join '') -ne 'device'){throw 'Select one authorized device using adb devices -l.'}
$device=((& $adb -s $Serial shell getprop ro.product.manufacturer) -join ' ')+' '+((& $adb -s $Serial shell getprop ro.product.model) -join ' ')
$api=((& $adb -s $Serial shell getprop ro.build.version.sdk) -join '')
$cpu=((& $adb -s $Serial shell getconf _NPROCESSORS_ONLN) -join '')
$mem=((& $adb -s $Serial shell cat /proc/meminfo |Select-String '^MemTotal:') -join '')
$hz=((& $adb -s $Serial shell dumpsys display |Select-String -Pattern 'mActiveSfDisplayMode=|mActiveModeId=' |Select -First 2) -join ' ')
$rows=@(); $ix=0
foreach($variant in $Order){
  $ix++; if($variant -eq 'before'){$p=$Before}else{$p=$After}
  $result=(& $adb -s $Serial install -r -t $p) -join ' ';if($result -notmatch 'Success'){throw "Install failed: $result"}
  & $adb -s $Serial shell am force-stop $Package
  $launch=(& $adb -s $Serial shell am start -W -n "$Package/com.valora.assets.MainActivity") -join ' '
  if($launch -match 'Error|Exception'){throw $launch}
  $samples=@()
  for($n=0;$n -lt 150;$n++){
    Start-Sleep -Seconds 1
    $processId=((& $adb -s $Serial shell pidof -s $Package 2>$null) -join '').Trim()
    if(!$processId){
      if($n -ge 10){throw "Test app or device disconnected during run $ix; sample excluded."}
      continue
    }
    $messages=(& $adb -s $Serial logcat -d --pid=$processId -v raw -s flutter:I)
    if(($messages -join " ") -match 'Unhandled Exception:'){throw "Flutter benchmark failed in run $ix; sample excluded."}
    $samples=@($messages|Select-String 'VALORA_ICON_BENCH (\{.*\})'|ForEach-Object { $_.Matches[0].Groups[1].Value|ConvertFrom-Json })
    if(@($samples|Where-Object glass -eq 'liquid').Count -gt 0){break}
  }
  if(@($samples|Where-Object glass -eq 'classic').Count -ne 1 -or @($samples|Where-Object glass -eq 'liquid').Count -ne 1){throw "Incomplete Flutter FrameTiming from run $ix; do not use partial results."}
  foreach($data in $samples){
    $data|Add-Member -NotePropertyName variant -NotePropertyValue $variant
    $data|Add-Member -NotePropertyName run -NotePropertyValue $ix
    $rows+=$data
    Write-Host ($data|ConvertTo-Json -Compress)
  }
  [ordered]@{model=$device;api=$api;logicalCpu=$cpu;guestMemory=$mem;display=$hz;samples=$rows}|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $OutFile -Encoding UTF8
}