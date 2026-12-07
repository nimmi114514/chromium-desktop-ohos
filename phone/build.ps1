param([Parameter(Mandatory)][string]$Project, [Parameter(Mandatory)][string]$Studio)
$ErrorActionPreference = 'Stop'
$env:DEVECO_SDK_HOME = Join-Path $Studio 'sdk'
$env:HVIGOR_HOME = Join-Path $Studio 'tools\hvigor'
$env:NODE_HOME = Join-Path $Studio 'tools\node'
$env:OHPM_HOME = Join-Path $Studio 'tools\ohpm'
$env:JAVA_HOME = Join-Path $Studio 'jbr'
$env:Path = "$env:NODE_HOME;$env:OHPM_HOME\bin;$env:JAVA_HOME\bin;$env:Path"
Set-Location -LiteralPath $Project
& "$env:NODE_HOME\node.exe" "$env:OHPM_HOME\bin\pm-cli.js" install --all
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& "$env:NODE_HOME\node.exe" "$env:HVIGOR_HOME\bin\hvigorw.js" --mode module -p module=chromium@default -p product=default -p buildMode=release assembleHap --no-daemon
exit $LASTEXITCODE
