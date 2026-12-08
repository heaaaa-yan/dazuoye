param(
  [string]$DevEcoRoot = 'C:/Program Files/Huawei/DevEco Studio'
)

$ErrorActionPreference = 'Stop'
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$nodeExecutable = Join-Path $DevEcoRoot 'tools/node/node.exe'
$hvigorScript = Join-Path $DevEcoRoot 'tools/hvigor/bin/hvigorw.js'
if (!(Test-Path -LiteralPath $nodeExecutable) -or !(Test-Path -LiteralPath $hvigorScript)) {
  throw '未找到 DevEco 自带构建工具，请通过 -DevEcoRoot 指定安装目录。'
}
$env:DEVECO_SDK_HOME = Join-Path $DevEcoRoot 'sdk'
$env:JAVA_HOME = Join-Path $DevEcoRoot 'jbr'
$buildDllDirectories = @(
  (Join-Path $DevEcoRoot 'sdk/default/hms/toolchains/lib'),
  (Join-Path $DevEcoRoot 'sdk/default/openharmony/previewer/common/bin'),
  (Join-Path $DevEcoRoot 'sdk/default/openharmony/toolchains'),
  (Join-Path $DevEcoRoot 'jbr/bin')
)
$originalProcessPath = $env:Path
try {
  $env:Path = ($buildDllDirectories -join ';') + ';' + $originalProcessPath
  Push-Location -LiteralPath $projectRoot
  try {
    & $nodeExecutable $hvigorScript --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
    $buildExitCode = $LASTEXITCODE
    if ($buildExitCode -ne 0) { throw "构建未通过，退出码 $buildExitCode" }
  } finally {
    Pop-Location
  }
} finally {
  $env:Path = $originalProcessPath
}
