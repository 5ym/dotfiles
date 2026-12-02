# Windows PowerShell 5.1 / PowerShell 7 共通のプロファイル。init.ps1 が $PROFILE からこのファイルを読むように設定する。

# Starship (設定は既定のまま)。init スクリプトを毎回生成すると起動が遅いので、starship.exe が更新されたときだけ作り直す
$starship = Get-Command starship -CommandType Application -ErrorAction SilentlyContinue
if ($starship) {
    $cache = Join-Path $env:LOCALAPPDATA 'starship\init.ps1'
    if (-not (Test-Path $cache) -or (Get-Item $starship.Source).LastWriteTime -gt (Get-Item $cache).LastWriteTime) {
        New-Item -ItemType Directory -Force (Split-Path $cache) | Out-Null
        & $starship.Source init powershell --print-full-init | Out-File $cache -Encoding utf8
    }
    . $cache
}

# PSReadLine の予測候補は既定だと明るい白を薄く (97;2) 出すので、ライトテーマでは見えない。
# GitHub Light の muted (#6E7781) にする。リストの選択行も既定は暗い背景 (256 色の 238) なので明るい青にする。
# Windows PowerShell 5.1 同梱の PSReadLine 2.0 には予測の色がないので除外。
if ((Get-Module PSReadLine).Version -ge [version]'2.1') {
    $esc = [char]27
    Set-PSReadLineOption -Colors @{
        InlinePrediction       = "$esc[38;2;110;119;129m"
        ListPredictionSelected = "$esc[48;2;221;244;255m"
    }
}

# フォルダごとに Claude Code のアカウントを分ける。今いるフォルダから上にたどって .claude-config-dir があれば、
# その中に書いた設定フォルダ (そのファイルからの相対パスか絶対パス) を CLAUDE_CONFIG_DIR にして claude を起動する。
# 環境変数は起動した claude にだけ渡し、シェルには残さない。
function claude {
    $exe = (Get-Command claude -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
    $dir = (Get-Location).ProviderPath
    $config = $null
    while ($dir) {
        $marker = Join-Path $dir '.claude-config-dir'
        if (Test-Path -LiteralPath $marker -PathType Leaf) {
            $target = (Get-Content -LiteralPath $marker -TotalCount 1).Trim()
            $config = if ([IO.Path]::IsPathRooted($target)) { $target } else { Join-Path $dir $target }
            break
        }
        $dir = Split-Path $dir -Parent
    }
    if (-not $config) { & $exe @args; return }
    $old = $env:CLAUDE_CONFIG_DIR
    $env:CLAUDE_CONFIG_DIR = $config
    try { & $exe @args } finally { $env:CLAUDE_CONFIG_DIR = $old }
}
