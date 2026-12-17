param([string]$Version)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
function Run([string]$Command, [string[]]$Arguments) {
    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Command failed ($LASTEXITCODE)" }
}
function Invoke-Git([string[]]$Arguments) { Run git $Arguments }
if ((Invoke-Git @('branch','--show-current')) -ne 'master') { throw 'Release from master only' }
if (Invoke-Git @('status','--porcelain')) { throw 'Commit or stash local changes first' }
Invoke-Git @('fetch','origin','master','--tags')
if ((Invoke-Git @('rev-parse','HEAD')) -ne (Invoke-Git @('rev-parse','origin/master'))) { throw 'Sync master with origin/master first' }
$current = (Get-Content VERSION -Raw).Trim()
if ($current -notmatch '^\d+(\.\d+){1,2}$') { throw 'Invalid current VERSION' }
$parts = $current.Split('.')
$parts[$parts.Length-1] = ([long]$parts[-1]+1).ToString()
$suggested = $parts -join '.'
if (-not $Version) {
    $Version = Read-Host "Current: $current. New version [$suggested]"
    if (-not $Version) { $Version = $suggested }
}
if ($Version -notmatch '^(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*)){1,2}$' -or $Version -eq $current) { throw 'Invalid or unchanged version' }
$tag = "v$Version"
if (Invoke-Git @('tag','--list',$tag)) { throw 'Tag already exists' }
if ((Read-Host "Publish $tag to origin/master? [y/N]") -ne 'y') { exit 0 }
$projects = @(Get-ChildItem -Path . -Directory | ForEach-Object { Get-ChildItem -Path $_.FullName -Filter '*.Tests.csproj' -File })
if ($projects.Count -eq 0) { throw 'No test projects found' }
foreach ($project in $projects) { Run dotnet @('test',$project.FullName,'-c','Release') }
if (Invoke-Git @('status','--porcelain')) { throw 'Tests changed working tree' }
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'VERSION'), "$Version`n", [Text.UTF8Encoding]::new($false))
Invoke-Git @('add','--','VERSION')
Invoke-Git @('commit','-m',"release: $Version")
Invoke-Git @('tag','-a',$tag,'-m',"Release $Version")
Invoke-Git @('push','--atomic','origin','master',"refs/tags/$tag")
Write-Host 'Release submitted: https://github.com/vanitoo/docxml-processor/actions'
Write-Host "https://github.com/vanitoo/docxml-processor/releases/tag/$tag"
