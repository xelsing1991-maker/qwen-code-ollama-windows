
$ErrorActionPreference = 'Stop'

# Путь к Qwen Code (можно настроить)
$qwenCommand = Get-Command 'qwen.cmd' -ErrorAction SilentlyContinue
if (-not $qwenCommand) {
    $qwenCommand = Get-Command 'qwen' -ErrorAction SilentlyContinue
}
if (-not $qwenCommand) {
    throw 'Qwen Code CLI was not found in PATH. Install @qwen-code/qwen-code first.'
}

# Путь к Ollama (можно настроить)
$ollamaCommand = Get-Command 'ollama.exe' -ErrorAction SilentlyContinue
if (-not $ollamaCommand) {
    throw 'Ollama was not found in PATH.'
}

$ollamaReady = $false

# Ожидание готовности Ollama (запускаем serve в скрытом окне, если нужно)
try {
    Invoke-RestMethod -Uri 'http://127.0.0.1:11434/api/version' -TimeoutSec 2 | Out-Null
    $ollamaReady = $true
}
catch {
    Start-Process -FilePath $ollamaCommand.Source -ArgumentList 'serve' -WindowStyle Hidden
    foreach ($attempt in 1..20) {
        Start-Sleep -Milliseconds 500
        try {
            Invoke-RestMethod -Uri 'http://127.0.0.1:11434/api/version' -TimeoutSec 2 | Out-Null
            $ollamaReady = $true
            break
        }
        catch {
            # Continue polling until Ollama is ready or the timeout expires.
        }
    }
}

if (-not $ollamaReady) {
    throw 'Ollama did not become ready at http://127.0.0.1:11434.'
}

$models = @(
    @{ Id = 'mimo-v2.6-qwen-code:64k'; Label = 'MiMo v2.6 9B Q4_K_M (64K)' }
    @{ Id = 'qwen3.5-64k:latest'; Label = 'Qwen 3.5 9B (64K)' }
)
$selectedModel = $models[0]
$qwenArgs = $args
if ($args.Count -eq 0) {
    Write-Host 'Выберите модель Qwen Code'
    for ($index = 0; $index -lt $models.Count; $index++) {
        Write-Host ('  {0}. {1}' -f ($index + 1), $models[$index].Label)
    }
    do {
        $choice = (Read-Host 'Номер модели (Enter — MiMo, 0 — выход)').Trim()
        if ($choice -eq '0') { exit 0 }
        if (!$choice) { $choice = '1' }
    } until ($choice -in '1', '2')
    $selectedModel = $models[[int]$choice - 1]

    $desktop = [Environment]::GetFolderPath('Desktop')
    if ((Get-Location).ProviderPath -in $desktop, $PSScriptRoot) {
        while ($true) {
            $folder = (Read-Host 'Путь к папке проекта или 0 для выхода').Trim().Trim('"')
            if ($folder -eq '0') { exit 0 }
            if ($folder -and (Test-Path -LiteralPath $folder -PathType Container)) {
                $projectPath = (Resolve-Path -LiteralPath $folder).ProviderPath
                if ($projectPath -ne $desktop) {
                    Set-Location -LiteralPath $projectPath
                    break
                }
            }
            Write-Host 'Укажите конкретную существующую папку проекта.' -ForegroundColor Yellow
        }
    }
    $qwenArgs = @('--chat-recording')
}

Write-Host ('Модель: {0} | Папка: {1}' -f $selectedModel.Label, (Get-Location).ProviderPath) -ForegroundColor Green
# Start Node directly so the npm CMD shim keeps its normal shell semantics.
$qwenDirectory = Split-Path -Parent $qwenCommand.Source
$qwenEntry = Join-Path $qwenDirectory 'node_modules/@qwen-code/qwen-code/cli-entry.js'
$nodePath = Join-Path $qwenDirectory 'node.exe'
if (!(Test-Path -LiteralPath $nodePath -PathType Leaf)) {
    $nodePath = (Get-Command 'node.exe' -ErrorAction Stop).Source
}
if (!(Test-Path -LiteralPath $qwenEntry -PathType Leaf)) {
    throw "Qwen Code entry script not found: $qwenEntry"
}
$previousComSpec = $env:ComSpec
try {
    $env:ComSpec = Join-Path $PSHOME 'pwsh.exe'
    & $nodePath $qwenEntry --model $selectedModel.Id @qwenArgs
    $qwenExitCode = $LASTEXITCODE
} finally {
    $env:ComSpec = $previousComSpec
}
exit $qwenExitCode
