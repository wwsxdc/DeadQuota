param(
 [string]$LogRoot = '',
 [string]$Destination = $PSScriptRoot,
 [string]$Session = '',
 [switch]$All
)
$ErrorActionPreference = 'Stop'
if ($Session -and $Session -notmatch '^[0-9.eE+-]+$') { throw 'Invalid session id' }
$roots = @($LogRoot)
if (!$LogRoot) {
 $roots = @('Zomboid/mod_storage/deadquota','Zomboid/Lua' | ForEach-Object {Join-Path $env:USERPROFILE $_} | Where-Object {Test-Path -LiteralPath $_})
}
if (!$roots.Count) { throw 'Log directory not found' }
$logs = @(Get-ChildItem -LiteralPath $roots -File | Where-Object {
 $_.Name -match '^DeadQuota_(server|client)_[0-9.eE+-]+\.log$'
} | Sort-Object LastWriteTime -Descending)
if (!$logs.Count) { throw 'No DeadQuota logs found. Specify -LogRoot if using a custom cache directory.' }
function Get-DeadQuotaSession($line) {
 $parts = $line -split '\|',7
 if ($parts.Length -eq 7) { return $parts[3] }
}
if (!$All -and !$Session) {
 $Session = Get-DeadQuotaSession (Get-Content -LiteralPath $logs[0].FullName -Encoding UTF8 -Tail 1)
 if (!$Session) { throw 'No session id in newest file. Use -Session or -All.' }
}
$chosen = @($logs | Where-Object {
 $All -or (Select-String -LiteralPath $_.FullName -SimpleMatch -Pattern "|$Session|" -Quiet)
})
if (!$chosen.Count) { throw 'No matching logs' }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$path = Join-Path $Destination ("DeadQuota-feedback-" + (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + ".zip")
$zip = [IO.Compression.ZipFile]::Open($path,[IO.Compression.ZipArchiveMode]::Create)
try {
 foreach ($file in $chosen) {
  $entry = $zip.CreateEntry($file.Name)
  $writer = New-Object IO.StreamWriter($entry.Open())
  try {
   foreach ($line in [IO.File]::ReadLines($file.FullName)) {
    if ($All -or (Get-DeadQuotaSession $line) -eq $Session) { $writer.WriteLine($line) }
   }
  } finally { $writer.Dispose() }
 }
 $writer = New-Object IO.StreamWriter($zip.CreateEntry('feedback.txt').Open())
 try {
  $writer.WriteLine("Session $Session")
  $writer.WriteLine("Build / host or dedicated / number of players")
  $writer.WriteLine("Time or event number / steps / expected / observed")
 } finally { $writer.Dispose() }
} finally { $zip.Dispose() }
Write-Output $path
