param([Parameter(Mandatory=$true)][string]$Serial,[Parameter(Mandatory=$true)][string]$Before,[Parameter(Mandatory=$true)][string]$After,[Parameter(Mandatory=$true)][string]$OutFile)
$ErrorActionPreference='Stop'
$adb=(Get-Command adb -ErrorAction Stop).Source
$sdk=Split-Path (Split-Path $adb)
$pkg='com.valora.assets.lowendbench'
$aapt=(Get-ChildItem (Join-Path $sdk 'build-tools') -Filter aapt.exe -Recurse | Sort-Object FullName -Descending | Select-Object -First 1).FullName
foreach($apk in @($Before,$After)){
 $meta=(& $aapt dump badging $apk) -join "`n"
 if($meta -notmatch "package: name='com.valora.assets.lowendbench'"){throw 'Wrong benchmark package'}
}
if ((& $adb -s $Serial get-state) -ne 'device'){throw 'No authorized device'}
$result=@()
$runs=@('before','after','after','before')
for($i=0;$i -lt $runs.Count;$i++){
  $phase=$runs[$i]
  $apk=if($phase -eq 'before'){$Before}else{$After}
  $install=& $adb -s $Serial install -r -t $apk
  if(($install -join ' ') -notmatch 'Success'){throw "Install failed $phase"}
  & $adb -s $Serial shell am force-stop $pkg
  Start-Sleep -Seconds 2
  $launch=& $adb -s $Serial shell am start -W -n "$pkg/com.valora.assets.MainActivity"
  if(($launch -join ' ') -match 'Error|Exception'){throw "Launch failed $phase"}
  $rows=@()
  for($s=0;$s -lt 120;$s++){
    Start-Sleep -Seconds 1
    $processId=((& $adb -s $Serial shell pidof -s $pkg 2>$null) -join '').Trim()
    if(!$processId){continue}
    $log=& $adb -s $Serial logcat -d --pid=$processId -v raw -s flutter:I
    if(($log -join ' ') -match 'Unhandled Exception'){throw 'Harness exception'}
    $rows=@($log|Select-String 'VALORA_LOWEND (\{.*\})'|ForEach-Object {$_.Matches[0].Groups[1].Value|ConvertFrom-Json})
    if(@($rows|Where-Object scenario -eq 'complete').Count -eq 1){break}
  }
  if($rows.Count -ne 6 -or @($rows |Where-Object phase -ne $phase).Count -ne 0){throw "Incomplete run $phase ($($rows.Count))"}
  $samples=@($rows|Where-Object scenario -ne 'complete')
  $result+= [ordered]@{run=$i+1;phase=$phase;samples=$samples}
  Write-Host ("Complete "+($i+1)+" "+$phase+" "+($samples|ConvertTo-Json -Depth 8 -Compress))
  $result |ConvertTo-Json -Depth 10|Set-Content -LiteralPath $OutFile -Encoding UTF8
  & $adb -s $Serial shell am force-stop $pkg
  Start-Sleep -Seconds 2
}
