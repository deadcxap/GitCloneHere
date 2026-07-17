param(
    [Parameter(Mandatory = $true)]
    [string]$TargetPath
)

Add-Type -AssemblyName PresentationFramework

function Show-ErrorBox {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text
    )

    [System.Windows.MessageBox]::Show(
        $Text,
        "Git Clone Here",
        [System.Windows.MessageBoxButton]::OK,
        [System.Windows.MessageBoxImage]::Error
    ) | Out-Null
}

# Проверяем целевую папку и переходим в неё.
try {
    if (-not (Test-Path -LiteralPath $TargetPath -PathType Container)) {
        throw "Папка не существует."
    }

    Set-Location -LiteralPath $TargetPath -ErrorAction Stop
}
catch {
    Show-ErrorBox "Не удалось открыть папку:`n$TargetPath`n`n$($_.Exception.Message)"
    exit 1
}

# Проверяем наличие Git.
$git = Get-Command git.exe -ErrorAction SilentlyContinue

if (-not $git) {
    Show-ErrorBox "Git не найден в PATH.`n`nУстановите Git for Windows или добавьте git.exe в переменную PATH."
    exit 1
}

# Получаем содержимое буфера обмена.
try {
    $clipboardText = Get-Clipboard -Raw -ErrorAction Stop
}
catch {
    Show-ErrorBox "Не удалось прочитать буфер обмена.`n`n$($_.Exception.Message)"
    exit 1
}

if ([string]::IsNullOrWhiteSpace($clipboardText)) {
    Show-ErrorBox "Буфер обмена пуст."
    exit 1
}

$url = $clipboardText.Trim()

# Не допускаем многострочное содержимое и пробелы внутри адреса.
if ($url -match '[\r\n]' -or $url -match '\s') {
    Show-ErrorBox "В буфере обмена должна находиться одна ссылка на Git-репозиторий.`n`n$url"
    exit 1
}

# Предварительно проверяем допустимый формат адреса.
$isGitUrl =
    $url -match '^https?://[^\s]+$' -or
    $url -match '^ssh://[^\s]+$' -or
    $url -match '^git://[^\s]+$' -or
    $url -match '^git@[^\s:]+:.+$'

if (-not $isGitUrl) {
    Show-ErrorBox "В буфере обмена нет корректной ссылки на Git-репозиторий.`n`n$url"
    exit 1
}

# Проверяем адрес с помощью самого Git, ничего не скачивая.
$checkResult = & $git.Source ls-remote $url 2>&1
$checkExitCode = $LASTEXITCODE

if ($checkExitCode -ne 0) {
    $details = ($checkResult | Out-String).Trim()

    if ([string]::IsNullOrWhiteSpace($details)) {
        $details = "Git не смог получить сведения об удалённом репозитории."
    }

    Show-ErrorBox "Ссылка не ведёт к доступному Git-репозиторию либо для него требуется авторизация.`n`n$url`n`n$details"
    exit 1
}

# Клонируем репозиторий в текущую папку.
$cloneResult = & $git.Source clone -- $url 2>&1
$cloneExitCode = $LASTEXITCODE

if ($cloneExitCode -ne 0) {
    $details = ($cloneResult | Out-String).Trim()

    if ([string]::IsNullOrWhiteSpace($details)) {
        $details = "Неизвестная ошибка Git."
    }

    Show-ErrorBox "Не удалось клонировать репозиторий.`n`n$details"
    exit 1
}

exit 0
