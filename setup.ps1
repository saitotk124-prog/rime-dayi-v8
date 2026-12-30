param(
    [string]$OriginalAppData = '',
    [switch]$NoPause,
    [switch]$DetectOnly,
    [switch]$Restore,
    [switch]$LibraryOnly
)

$ErrorActionPreference = 'Stop'
try {
    [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
    $OutputEncoding = New-Object System.Text.UTF8Encoding($false)
} catch {}

$PackageDir = Split-Path -Parent $MyInvocation.MyCommand.Path

$ConfigFiles = @(
    'lua\dayi_ms.lua',
    'dayi_punct.dict.yaml',
    'dayi4.extended.dict.yaml',
    'dayi3.extended.dict.yaml',
    'dayi4.schema.yaml',
    'dayi4.dict.yaml',
    'dayi3.schema.yaml',
    'dayi3.dict.yaml',
    'dayi4.custom.yaml',
    'dayi3.custom.yaml',
    'default.custom.yaml',
    'weasel.custom.yaml'
)
$WeaselTip = '0404:{A3F4CDED-B1E9-41EE-9CA6-7B4D0DE6CB0A}{3D02CAB6-2B8E-4781-BA20-1C9267529467}'

$SourceHashes = @{
    3 = '4CC07724E24F638A7BC59F5335AD5881EA10834B0C37AE475B261F01D45C4E21'
    4 = '0291A6FFDD211FD4142EC733EE72C53D2B6A0587B6C35FFDBB04DF44FA3760D5'
}
$DictHashes = @{
    3 = 'BEDDA39EC6844EBDB3FD1DEEA783865C2C0A3C6E70F3C86F44F23545B482C130'
    4 = '704FA821E887B8DC1F686B33D32C19B9658BF2F935A255984D3EA681BD28B97A'
}
$SchemaHashes = @{
    3 = '8938A6C4730CB795DE7E95D72C01705683F6B24C65092B40C39677B7B452B73A'
    4 = '94DD2E3C426572645EE0CB3A4E616EFD059CBC71D8BE6EDB07B500794EB760D6'
}

function Get-RegValue([string]$Path, [string]$Name) {
    $key = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
    if ($null -eq $key) { return $null }
    return $key.GetValue($Name, $null)
}

function Find-Weasel {
    $roots = New-Object System.Collections.Generic.List[string]
    $candidates = New-Object System.Collections.Generic.List[string]
    foreach ($p in @('HKLM:\SOFTWARE\WOW6432Node\Rime\Weasel', 'HKLM:\SOFTWARE\Rime\Weasel', 'HKCU:\SOFTWARE\Rime\Weasel')) {
        $root = Get-RegValue $p 'WeaselRoot'
        if ($root) { $candidates.Add([Environment]::ExpandEnvironmentVariables([string]$root)) }
        $install = Get-RegValue $p 'InstallDir'
        if ($install) { $roots.Add([Environment]::ExpandEnvironmentVariables([string]$install)) }
    }
    foreach ($p in @($env:ProgramW6432, $env:ProgramFiles, [Environment]::GetEnvironmentVariable('ProgramFiles(x86)'), 'C:\Program Files')) {
        if ($p) { $roots.Add((Join-Path $p 'Rime')) }
    }

    # Prefer the registered active installation.
    foreach ($p in @('HKLM:\SOFTWARE\WOW6432Node\Rime\Weasel', 'HKLM:\SOFTWARE\Rime\Weasel')) {
        $root = Get-RegValue $p 'WeaselRoot'
        if ($root) {
            $root = [Environment]::ExpandEnvironmentVariables([string]$root)
            if ((Test-Path -LiteralPath (Join-Path $root 'WeaselDeployer.exe') -PathType Leaf) -and
                (Test-Path -LiteralPath (Join-Path $root 'WeaselServer.exe') -PathType Leaf)) { return $root }
        }
    }

    $found = @()
    foreach ($root in @($roots | Select-Object -Unique)) {
        if (Test-Path -LiteralPath $root -PathType Container) {
            $found += @(Get-ChildItem -LiteralPath $root -Directory -Filter 'weasel-*' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        }
    }
    $found = @($found | Sort-Object -Descending)
    foreach ($c in @($found)) { $candidates.Add($c) }
    foreach ($c in $candidates) {
        if ((Test-Path -LiteralPath (Join-Path $c 'WeaselDeployer.exe') -PathType Leaf) -and
            (Test-Path -LiteralPath (Join-Path $c 'WeaselServer.exe') -PathType Leaf)) {
            return $c
        }
    }
    return $null
}

function Invoke-AndWait([string]$Exe, [string]$Arguments, [int]$TimeoutSeconds = 0) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe
    $psi.Arguments = $Arguments
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.WorkingDirectory = Split-Path -Parent $Exe
    $proc = [Diagnostics.Process]::Start($psi)
    try {
        if ($TimeoutSeconds -gt 0) {
            if (-not $proc.WaitForExit($TimeoutSeconds * 1000)) {
                throw ('程式等候時間過長：' + (Split-Path -Leaf $Exe))
            }
        } else {
            $proc.WaitForExit()
        }
        return $proc.ExitCode
    } finally {
        $proc.Dispose()
    }
}

function Normalize-Path([string]$Path) {
    return [IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables($Path)).TrimEnd([char]92)
}

function Get-FileSha([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

function Add-WeaselLanguage {
    $list = Get-WinUserLanguageList
    $language = $null
    foreach ($item in $list) {
        $lcid = -1
        try { $lcid = [Globalization.CultureInfo]::GetCultureInfo($item.LanguageTag).LCID } catch {}
        if ($lcid -eq 0x0404) { $language = $item; break }
    }
    $suffix = $WeaselTip.Substring($WeaselTip.IndexOf(':') + 1)
    if ($null -ne $language) {
        foreach ($tip in $language.InputMethodTips) {
            $idx = $tip.IndexOf(':')
            if ($idx -ge 0 -and $tip.Substring($idx + 1) -ieq $suffix) {
                Write-Host '小狼毫已在中文（台灣）輸入法清單中。'
                return
            }
        }
    } else {
        $language = (New-WinUserLanguageList 'zh-Hant-TW')[0]
        $list.Add($language)
    }
    [void]$language.InputMethodTips.Add($WeaselTip)
    Set-WinUserLanguageList -LanguageList $list -Force

    $present = $false
    foreach ($item in (Get-WinUserLanguageList)) {
        foreach ($tip in $item.InputMethodTips) {
            if ($tip -ieq $WeaselTip) { $present = $true }
        }
    }
    if (-not $present) { throw '無法把小狼毫加入 Windows 輸入法清單，請到 Windows 的語言設定手動新增。' }
    Write-Host '已將小狼毫加入中文（台灣）輸入法清單，原本的輸入法都有保留。'
}

# 在使用者自己的電腦上將原始碼表轉換成小狼毫格式，不更改編碼。
function Split-CinLines([string]$Text) {
    $pattern = '\r\n|[\n\r\u000b\u000c\u001c\u001d\u001e\u0085\u2028\u2029]'
    $items = [regex]::Split($Text, $pattern)
    $list = New-Object 'System.Collections.Generic.List[string]'
    for ($i = 0; $i -lt $items.Length; $i++) {
        if ($i -eq $items.Length - 1 -and $items[$i].Length -eq 0) { break }
        $list.Add($items[$i])
    }
    return ,$list
}

function Convert-DayiCin([byte[]]$Bytes, [int]$N) {
    $utf8 = New-Object System.Text.UTF8Encoding($false, $true)
    $ws = New-Object System.Text.RegularExpressions.Regex '[\u0009-\u000d\u001c-\u0020\u0085\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000]+'
    $text = $utf8.GetString($Bytes)
    $alphabet = '0123456789/.,;abcdefghijklmnopqrstuvwxyz'
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    $sb = New-Object System.Text.StringBuilder
    $sid = 'dayi' + $N
    $header = "# Rime dictionary" + [char]10 + "# encoding: utf-8" + [char]10 +
        "# Source: https://github.com/chinese-opendesktop/cin-tables/blob/ea28d61b50950b3738e3f401e5828478d303d0fe/$sid.cin" + [char]10 +
        "# 大易碼表由太易資訊公司授權開放使用；僅轉換格式，未更改編碼。" + [char]10 +
        "---" + [char]10 + "name: $sid" + [char]10 + 'version: "ea28d61"' + [char]10 +
        "sort: original" + [char]10 + "use_preset_vocabulary: false" + [char]10 + "..." + [char]10
    [void]$sb.Append($header)

    $inside = $false
    foreach ($line in (Split-CinLines $text)) {
        if ($line -ceq '%chardef begin') { $inside = $true; continue }
        if ($line -ceq '%chardef end') { $inside = $false; continue }
        if (-not $inside) { continue }
        if ($line.StartsWith('#', [StringComparison]::Ordinal)) { continue }
        $parts = @($ws.Split($line) | Where-Object { $_.Length -gt 0 })
        if ($parts.Count -lt 2) { continue }
        $code = [string]$parts[0]
        $value = [string]::Join(' ', [string[]]$parts[1..($parts.Count - 1)])
        if ($N -eq 3) {
            $valid = $true
            foreach ($ch in $code.ToCharArray()) {
                if ($alphabet.IndexOf($ch) -lt 0) { $valid = $false; break }
            }
            if (-not $valid) { continue }
            $count = 0
            for ($j = 0; $j -lt $value.Length; $j++) {
                if ([char]::IsHighSurrogate($value[$j]) -and ($j + 1) -lt $value.Length -and [char]::IsLowSurrogate($value[$j + 1])) { $j++ }
                $count++
            }
            # 三碼方案沿用原本的單字輸入方式。
            if ($count -gt 1) { continue }
        }
        if ($seen.Add($code + [char]9 + $value)) {
            [void]$sb.Append($value).Append([char]9).Append($code).Append([char]10)
        }
    }
    return ,($utf8.GetBytes($sb.ToString()))
}

# 輸入時顯示的字根，也在安裝時從下載的碼表產生。
function Set-DayiRootDisplay([byte[]]$SchemaBytes, [byte[]]$CinBytes) {
    $ws = New-Object System.Text.RegularExpressions.Regex '[\u0009-\u000d\u001c-\u0020\u0085\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000]+'
    $utf8 = New-Object System.Text.UTF8Encoding($false, $true)
    $keys = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::Ordinal)
    $keymode = $false
    foreach ($line in (Split-CinLines ($utf8.GetString($CinBytes)))) {
        if ($line -ceq '%keyname begin') { $keymode = $true; continue }
        if ($line -ceq '%keyname end') { $keymode = $false; continue }
        if ($keymode) {
            $parts = @($ws.Split($line) | Where-Object { $_.Length -gt 0 })
            if ($parts.Count -ge 2) {
                $keys[[string]$parts[0]] = [string]::Join(' ', [string[]]$parts[1..($parts.Count - 1)])
            }
        }
    }
    $roots = New-Object System.Text.StringBuilder
    foreach ($ch in '0123456789/.,;abcdefghijklmnopqrstuvwxyz'.ToCharArray()) {
        $k = [string]$ch
        if (-not $keys.ContainsKey($k)) { throw '碼表缺少字根資料，無法產生設定。' }
        [void]$roots.Append($keys[$k])
    }
    $schema = $utf8.GetString($SchemaBytes)
    $marker = '__DAYI_ROOTS__'
    if (-not $schema.Contains($marker)) { throw '方案檔格式不正確，請重新下載。' }
    return ,($utf8.GetBytes($schema.Replace($marker, $roots.ToString())))
}

function Save-DayiDownload([string]$Url, [string]$Destination) {
    $lastError = $null
    for ($try = 1; $try -le 3; $try++) {
        $client = New-Object System.Net.WebClient
        try {
            $client.Headers.Add('User-Agent', 'rime-dayi-v8')
            $client.DownloadFile($Url, $Destination)
            return
        } catch {
            $lastError = $_.Exception
        } finally {
            $client.Dispose()
        }
        if ($try -lt 3) { Start-Sleep -Seconds 2 }
    }
    throw ('無法從 GitHub 下載大易碼表，請確認網路連線後再試一次。原本的設定沒有變更。詳情：' + $lastError.Message)
}

function Copy-DayiDirectory([string]$From, [string]$To) {
    $rootItem = Get-Item -LiteralPath $From -Force
    if ($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw ('這個資料夾是連結，為了安全起見已停止：' + $From)
    }
    [void][IO.Directory]::CreateDirectory($To)
    foreach ($item in @(Get-ChildItem -LiteralPath $From -Force)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw ('這個檔案或資料夾是連結，為了安全起見已停止：' + $item.FullName)
        }
        $dest = Join-Path $To $item.Name
        if ($item.PSIsContainer) {
            Copy-DayiDirectory $item.FullName $dest
        } else {
            [IO.File]::Copy($item.FullName, $dest, $false)
            if ((Get-FileSha $item.FullName) -ne (Get-FileSha $dest)) {
                throw ('複製後檢查不一致：' + $item.FullName)
            }
        }
    }
}

function New-DayiBackupDir([string]$BaseDir, [string]$Prefix) {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $base = Join-Path $BaseDir ($Prefix + $stamp)
    $path = $base
    $i = 1
    while (Test-Path -LiteralPath $path) {
        $path = $base + '-' + $i
        $i++
    }
    [void][IO.Directory]::CreateDirectory($path)
    return $path
}

function Stop-DayiWeasel([string]$Weasel) {
    $session = [Diagnostics.Process]::GetCurrentProcess().SessionId
    $running = @(Get-Process -Name WeaselServer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session })
    if ($running.Count -gt 0) {
        [void](Invoke-AndWait (Join-Path $Weasel 'WeaselServer.exe') '/quit' 15)
        for ($i = 0; $i -lt 20; $i++) {
            if (-not (Get-Process -Name WeaselServer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session })) { return }
            Start-Sleep -Milliseconds 250
        }
        throw '小狼毫仍在執行，無法安全備份。請先關閉小狼毫，再試一次。'
    }
}

function Start-DayiWeasel([string]$Weasel) {
    $session = [Diagnostics.Process]::GetCurrentProcess().SessionId
    if (-not (Get-Process -Name WeaselServer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session })) {
        Start-Process -FilePath (Join-Path $Weasel 'WeaselServer.exe') -WorkingDirectory $Weasel -WindowStyle Hidden
        Start-Sleep -Seconds 1
    }
}

function Invoke-DayiDeploy([string]$Weasel) {
    Start-DayiWeasel $Weasel
    $code = $null
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        $code = Invoke-AndWait (Join-Path $Weasel 'WeaselDeployer.exe') '/deploy' 180
        if ($code -eq 0) { return }
        if ($attempt -lt 3) { Start-Sleep -Seconds 2 }
    }
    throw ('小狼毫部署失敗（錯誤代碼 ' + $code + '）。請關閉小狼毫的設定視窗後再試一次。')
}

function Get-DayiPath([string]$Base, [string]$Relative) {
    return (Join-Path $Base ($Relative.Replace('\', [string][IO.Path]::DirectorySeparatorChar)))
}

if ($LibraryOnly) { return }

if ($DetectOnly) {
    $detected = Find-Weasel
    if ($detected) { Write-Output ('已找到小狼毫：' + $detected) } else { Write-Output '尚未安裝小狼毫。' }
    exit 0
}

$exitCode = 0
$mutex = $null
$hasMutex = $false
$backupDir = $null
$tempDir = $null
$weasel = $null
$stopped = $false

try {
    Write-Host ''
    Write-Host '小狼毫大易輸入法設定' -ForegroundColor Cyan
    Write-Host ''

    $created = $false
    $mutex = New-Object System.Threading.Mutex($true, 'Local\DayiPackageInstaller', [ref]$created)
    $hasMutex = $created
    if (-not $hasMutex) { throw '已經有另一個安裝或還原視窗正在執行，請等它完成。' }

    if (-not $OriginalAppData) { $OriginalAppData = $env:APPDATA }
    if (-not $OriginalAppData -or -not [IO.Path]::IsPathRooted($OriginalAppData)) {
        throw '找不到目前使用者的設定資料夾，無法繼續。'
    }
    if ((Normalize-Path $OriginalAppData) -ine (Normalize-Path $env:APPDATA)) {
        throw '目前執行的帳號和開啟安裝程式的帳號不同。請用平常使用的帳號，直接點兩下「安裝.cmd」。'
    }
    $target = Join-Path $OriginalAppData 'Rime'

    $userKey = 'HKCU:\Software\Rime\Weasel'
    $customDir = Get-RegValue $userKey 'RimeUserDir'
    if ($customDir -and ((Normalize-Path ([string]$customDir)) -ine (Normalize-Path $target))) {
        throw ('小狼毫目前使用自訂的設定資料夾：' + $customDir + '。為了避免設定放錯位置，已停止執行。')
    }

    $weasel = Find-Weasel
    if (-not $weasel) {
        throw ('找不到小狼毫。請先到官方頁面安裝小狼毫（建議 0.18.0，安裝時選擇繁體中文）：' + [Environment]::NewLine +
            'https://github.com/rime/weasel/releases' + [Environment]::NewLine +
            '安裝完成後，再點兩下「安裝.cmd」。')
    }
    Write-Host '[1/4] 已找到小狼毫，將保留目前安裝的版本。'

    for ($i = 0; $i -lt 30; $i++) {
        if (-not (Get-Process -Name WeaselDeployer -ErrorAction SilentlyContinue)) { break }
        Start-Sleep -Seconds 1
    }
    if (Get-Process -Name WeaselDeployer -ErrorAction SilentlyContinue) {
        throw '小狼毫的設定視窗仍在開啟或正在部署。請關閉該視窗後再試一次。'
    }

    if ($Restore) {
        $backups = @(Get-ChildItem -LiteralPath $OriginalAppData -Directory -Force | Where-Object {
            $_.Name -like 'Rime-大易備份-*' -and (Test-Path -LiteralPath (Join-Path $_.FullName '還原資訊.json') -PathType Leaf)
        } | Sort-Object Name -Descending)
        if ($backups.Count -eq 0) { throw '找不到這個安裝程式建立的備份。舊版安裝包的備份，請依說明手動還原。' }

        Write-Host '請選擇要還原的備份：'
        for ($i = 0; $i -lt $backups.Count; $i++) {
            Write-Host (('  {0}. {1}' -f ($i + 1), $backups[$i].Name))
        }
        $answer = Read-Host '輸入編號後按 Enter（直接按 Enter 取消）'
        if (-not $answer) {
            Write-Host '已取消還原。'
        } else {
            $index = 0
            if (-not [int]::TryParse($answer, [ref]$index) -or $index -lt 1 -or $index -gt $backups.Count) {
                throw '輸入的編號不正確，沒有變更任何設定。'
            }
            $chosen = $backups[$index - 1].FullName
            $info = [IO.File]::ReadAllText((Join-Path $chosen '還原資訊.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
            if (-not $info.complete) { throw '這份備份不完整，無法還原。' }
            Write-Host '還原會把整個小狼毫設定資料夾換回備份當時的狀態。目前的設定也會另外保存。'
            $confirm = Read-Host '確定要還原嗎？輸入 Y 後按 Enter'
            if ($confirm -ieq 'Y') {
                $stopped = $true
                Stop-DayiWeasel $weasel
                $safety = New-DayiBackupDir $OriginalAppData 'Rime-大易還原前-'
                $currentSaved = Join-Path $safety 'Rime'
                $hadCurrent = Test-Path -LiteralPath $target -PathType Container
                $moved = $false
                try {
                    if ($hadCurrent) {
                        [IO.Directory]::Move($target, $currentSaved)
                        $moved = $true
                    }
                    if ($info.existed) {
                        Copy-DayiDirectory (Join-Path $chosen 'Rime') $target
                    }
                } catch {
                    if (($moved -or -not $hadCurrent) -and (Test-Path -LiteralPath $target)) { Remove-Item -LiteralPath $target -Recurse -Force }
                    if ($moved) { [IO.Directory]::Move($currentSaved, $target) }
                    throw
                }
                Write-Host ('還原完成。還原前的設定保存在：' + $safety)
                if ($info.existed) {
                    Invoke-DayiDeploy $weasel
                } else {
                    Start-DayiWeasel $weasel
                }
                $stopped = $false
            } else {
                Write-Host '已取消還原。'
            }
        }
    } else {
        $source = Join-Path $PackageDir 'Rime'
        foreach ($f in $ConfigFiles) {
            if ($f -eq 'dayi3.dict.yaml' -or $f -eq 'dayi4.dict.yaml') { continue }
            if (-not (Test-Path -LiteralPath (Get-DayiPath $source $f) -PathType Leaf)) {
                throw ('缺少檔案：' + $f + '。請先把整個壓縮檔解壓縮，再試一次。')
            }
        }
        if (Test-Path -LiteralPath $target) {
            if (-not (Test-Path -LiteralPath $target -PathType Container)) { throw ('這個位置應該是資料夾：' + $target) }
        }
        foreach ($f in $ConfigFiles) {
            $dest = Get-DayiPath $target $f
            if (Test-Path -LiteralPath $dest) {
                $item = Get-Item -LiteralPath $dest -Force
                if ($item.PSIsContainer) { throw ('這個位置應該是檔案，卻是資料夾：' + $dest) }
                if ($item.IsReadOnly) { throw ('這個設定檔是唯讀的，請取消唯讀後再試一次：' + $dest) }
                if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw ('這個設定檔是連結，為了安全起見已停止：' + $dest) }
            }
        }
        $luaDir = Join-Path $target 'lua'
        if (Test-Path -LiteralPath $luaDir) {
            if ((Get-Item -LiteralPath $luaDir -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw ('這個資料夾是連結，為了安全起見已停止：' + $luaDir)
            }
        }

        Write-Host '[2/4] 正在從原始出處下載大易碼表，並在這台電腦上轉換……'
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $tempDir = Join-Path ([IO.Path]::GetTempPath()) ('rime-dayi-v8-' + [Guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($tempDir)
        $stage = Join-Path $tempDir 'Rime'
        [void][IO.Directory]::CreateDirectory((Join-Path $stage 'lua'))
        foreach ($f in $ConfigFiles) {
            if ($f -eq 'dayi3.dict.yaml' -or $f -eq 'dayi4.dict.yaml') { continue }
            [IO.File]::Copy((Get-DayiPath $source $f), (Get-DayiPath $stage $f), $false)
        }

        $commit = 'ea28d61b50950b3738e3f401e5828478d303d0fe'
        foreach ($n in @(3, 4)) {
            $sid = 'dayi' + $n
            $cinPath = Join-Path $tempDir ($sid + '.cin')
            $url = "https://raw.githubusercontent.com/chinese-opendesktop/cin-tables/$commit/$sid.cin"
            Save-DayiDownload $url $cinPath
            if ((Get-FileSha $cinPath) -ne $SourceHashes[$n]) {
                throw ('下載的 ' + $sid + '.cin 檢查未通過，檔案可能損壞。原本的設定沒有變更。')
            }
            $cinBytes = [IO.File]::ReadAllBytes($cinPath)
            $dictPath = Join-Path $stage ($sid + '.dict.yaml')
            [IO.File]::WriteAllBytes($dictPath, (Convert-DayiCin $cinBytes $n))
            if ((Get-FileSha $dictPath) -ne $DictHashes[$n]) {
                throw ('轉換後的 ' + $sid + ' 碼表檢查未通過。原本的設定沒有變更。')
            }
            $schemaPath = Join-Path $stage ($sid + '.schema.yaml')
            [IO.File]::WriteAllBytes($schemaPath, (Set-DayiRootDisplay ([IO.File]::ReadAllBytes($schemaPath)) $cinBytes))
            if ((Get-FileSha $schemaPath) -ne $SchemaHashes[$n]) {
                throw ('產生的 ' + $sid + ' 方案檔和預期不同，請重新下載完整的設定檔。原本的設定沒有變更。')
            }
        }

        Write-Host '[3/4] 正在備份原有設定，並套用大易設定……'
        $stopped = $true
        Stop-DayiWeasel $weasel
        $backupDir = New-DayiBackupDir $OriginalAppData 'Rime-大易備份-'
        $existed = Test-Path -LiteralPath $target -PathType Container
        $added = @()
        foreach ($f in $ConfigFiles) {
            if (-not (Test-Path -LiteralPath (Get-DayiPath $target $f))) { $added += $f }
        }
        if ($existed) { Copy-DayiDirectory $target (Join-Path $backupDir 'Rime') }
        $utf8 = New-Object System.Text.UTF8Encoding($true)
        $infoPath = Join-Path $backupDir '還原資訊.json'
        $infoText = ([ordered]@{ complete = $true; existed = [bool]$existed; added = @($added) } | ConvertTo-Json)
        [IO.File]::WriteAllText($infoPath, $infoText, $utf8)
        Write-Host ('備份完成：' + $backupDir)

        $written = @()
        try {
            [void][IO.Directory]::CreateDirectory($target)
            foreach ($f in $ConfigFiles) {
                $src = Get-DayiPath $stage $f
                $dest = Get-DayiPath $target $f
                [void][IO.Directory]::CreateDirectory((Split-Path -Parent $dest))
                $written += $f
                [IO.File]::Copy($src, $dest, $true)
                [IO.File]::SetLastWriteTime($dest, (Get-Date))
                if ((Get-FileSha $src) -ne (Get-FileSha $dest)) {
                    throw ('設定檔複製後檢查不一致：' + $f)
                }
            }
        } catch {
            foreach ($f in $written) {
                try {
                    $dest = Get-DayiPath $target $f
                    $old = Get-DayiPath (Join-Path $backupDir 'Rime') $f
                    if (Test-Path -LiteralPath $old -PathType Leaf) {
                        [IO.File]::Copy($old, $dest, $true)
                    } elseif (Test-Path -LiteralPath $dest -PathType Leaf) {
                        Remove-Item -LiteralPath $dest -Force
                    }
                } catch {
                    Write-Host ('有檔案未能復原，請使用備份還原：' + $f) -ForegroundColor Red
                }
            }
            throw
        }

        if (-not (Get-RegValue $userKey 'Profile')) {
            if (-not (Test-Path -LiteralPath $userKey)) { [void](New-Item -Path $userKey -Force) }
            [void](New-ItemProperty -LiteralPath $userKey -Name 'Profile' -Value 'hant' -PropertyType String -Force)
            [void](New-ItemProperty -LiteralPath $userKey -Name 'Hant' -Value 1 -PropertyType DWord -Force)
            [void](New-ItemProperty -LiteralPath $userKey -Name 'Language' -Value 'cht' -PropertyType String -Force)
        }

        Write-Host '[4/4] 正在讓大易設定生效……'
        Invoke-DayiDeploy $weasel
        foreach ($schema in @('dayi4', 'dayi3')) {
            $built = Join-Path (Join-Path $target 'build') ($schema + '.schema.yaml')
            if (-not (Test-Path -LiteralPath $built -PathType Leaf)) {
                throw ('部署後找不到 ' + $schema + ' 的設定，請再執行一次安裝。')
            }
            $text = [IO.File]::ReadAllText($built, [Text.Encoding]::UTF8)
            if ($text -notmatch 'dayi_ms') { throw ('大易設定沒有正確生效：' + $schema) }
        }
        $defaultBuilt = Join-Path (Join-Path $target 'build') 'default.yaml'
        if (-not (Test-Path -LiteralPath $defaultBuilt -PathType Leaf)) { throw '部署後找不到小狼毫的主要設定。' }
        $defaultText = [IO.File]::ReadAllText($defaultBuilt, [Text.Encoding]::UTF8)
        if ($defaultText -notmatch 'schema:\s*dayi4' -or $defaultText -notmatch 'schema:\s*dayi3') {
            throw '部署後沒有啟用大易三碼和大易四碼，請再執行一次安裝。'
        }

        Add-WeaselLanguage
        $stopped = $false
        Write-Host ''
        Write-Host '完成！小狼毫大易輸入法已經可以使用了。' -ForegroundColor Green
        Write-Host '請按 Win + 空白鍵，選擇「小狼毫」。'
        Write-Host '打法請看同一個資料夾裡的「教學.md」。祝您打字愉快！'
        Write-Host '如果暫時找不到小狼毫，請儲存工作並重新登入 Windows 或重新開機。'
    }
} catch {
    $exitCode = 1
    Write-Host ''
    Write-Host ('沒有完成：' + $_.Exception.Message) -ForegroundColor Red
    if ($backupDir -and (Test-Path -LiteralPath $backupDir)) {
        Write-Host ('備份位置：' + $backupDir)
    }
} finally {
    if ($stopped -and $weasel) {
        try { Start-DayiWeasel $weasel } catch {}
    }
    if ($tempDir -and (Test-Path -LiteralPath $tempDir)) {
        try { Remove-Item -LiteralPath $tempDir -Recurse -Force } catch {}
    }
    if ($hasMutex -and $mutex) { $mutex.ReleaseMutex() }
    if ($mutex) { $mutex.Dispose() }
}

if (-not $NoPause) {
    Write-Host ''
    [void](Read-Host '請按 Enter 鍵關閉這個視窗')
}
exit $exitCode
