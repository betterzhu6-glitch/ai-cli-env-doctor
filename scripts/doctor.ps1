# ==============================================================================
# AI CLI Environment Doctor (v1.1.0)
# 适用平台 : Windows PowerShell 5.1 / PowerShell 7+
# 支持工具 : OpenAI Codex CLI | Anthropic Claude Code | Google Gemini CLI
# 使用方式 : .\scripts\doctor.ps1 [-Target All|Codex|Claude|Gemini] [-Redact] [-NoPause]
# ==============================================================================

[CmdletBinding()]
param(
    [ValidateSet('All', 'Codex', 'Claude', 'Gemini')]
    [Alias('t')]
    [string]$Target = 'All',

    [Alias('r')]
    [switch]$Redact,

    [Alias('n')]
    [switch]$NoPause,

    [Alias('h')]
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'SilentlyContinue'

if ($Help) {
    Write-Host '用法: .\scripts\doctor.ps1 [-Target All|Codex|Claude|Gemini] [-Redact] [-NoPause]'
    Write-Host '  -Target,  -t   指定检测对象：All（默认全检）| Codex | Claude | Gemini'
    Write-Host '  -Redact,  -r   脱敏模式（隐藏真实 IP 与代理凭据，适合截图/录屏/提 Issue）'
    Write-Host '  -NoPause, -n   运行结束后直接退出，不保持界面（适合自动化脚本/CI）'
    Write-Host ''
    Write-Host '功能说明:'
    Write-Host '  一键排查 Codex CLI / Claude Code / Gemini CLI 常见的 403 拦截、代理未继承、'
    Write-Host '  1455 回调端口占用、API Key 环境变量冲突、IPv6 双栈泄漏及系统时钟偏移问题。'
    exit 0
}

try {
    $proto = [Net.SecurityProtocolType]::Tls12
    if ([Enum]::GetNames([Net.SecurityProtocolType]) -contains 'Tls13') {
        $proto = $proto -bor [Net.SecurityProtocolType]::Tls13
    }
    [Net.ServicePointManager]::SecurityProtocol = $proto
} catch {}

$script:PassCount = 0
$script:WarnCount = 0
$script:FailCount = 0
$script:NoColor = -not [string]::IsNullOrEmpty($env:NO_COLOR)
$script:FixHints = New-Object System.Collections.Generic.List[string]
$script:UtmBase = 'utm_source=github&utm_medium=script_menu&utm_campaign=ai-cli-env-doctor'
$script:RepoUrl = 'https://github.com/betterzhu6-glitch/ai-cli-env-doctor'
$script:CodexGuideUrl = 'https://github.com/betterzhu6-glitch/codex-login-troubleshooter'
$script:CodexSmsUrl = "https://goodshopit.online/products/codex-phone-once-channel-2?$($script:UtmBase)&utm_content=menu-codex-sms"
$script:GptPlusUrl = "https://goodshopit.online/products/goodshop-gpt-plus-direct?$($script:UtmBase)&utm_content=menu-gpt-plus"
$script:ClaudeCatUrl = "https://goodshopit.online/categories/claude-recharge?$($script:UtmBase)&utm_content=menu-claude-cat"
$script:GeminiJpUrl = "https://goodshopit.online/products/google-ai-jp?$($script:UtmBase)&utm_content=menu-gemini-jp"
$script:GoogleSmsUrl = "https://goodshopit.online/products/goodshop-google-sms-once?$($script:UtmBase)&utm_content=menu-google-sms"
$script:WelfareHomeUrl = "https://gptwelfare.com/?$($script:UtmBase)&utm_content=menu-welfare-home"

$script:CheckCodex  = ($Target -eq 'All' -or $Target -eq 'Codex')
$script:CheckClaude = ($Target -eq 'All' -or $Target -eq 'Claude')
$script:CheckGemini = ($Target -eq 'All' -or $Target -eq 'Gemini')

# ----------------------------- 辅助函数 ---------------------------------------
function Write-ColorLine {
    param([string]$Text, [ConsoleColor]$Color = [ConsoleColor]::Gray, [switch]$NoNewline)
    if ($script:NoColor) {
        if ($NoNewline) { Write-Host -NoNewline $Text } else { Write-Host $Text }
    } else {
        if ($NoNewline) { Write-Host -NoNewline $Text -ForegroundColor $Color } else { Write-Host $Text -ForegroundColor $Color }
    }
}

function Add-FixHint {
    param([string]$Hint)
    if (-not [string]::IsNullOrWhiteSpace($Hint) -and -not $script:FixHints.Contains($Hint)) {
        $script:FixHints.Add($Hint)
    }
}

function Write-Banner {
    $utcNow = [DateTime]::UtcNow.ToString('yyyy-MM-dd HH:mm:ss')
    $osVer = [System.Environment]::OSVersion.VersionString
    $psVer = $PSVersionTable.PSVersion.ToString()
    $redactLabel = if ($Redact) { '已开启（脱敏）' } else { '标准模式' }

    Write-ColorLine '======================================================================' -Color Cyan
    Write-ColorLine '     AI CLI Environment Doctor (v1.1.0 · Codex / Claude / Gemini)' -Color Cyan
    Write-ColorLine '======================================================================' -Color Cyan
    Write-ColorLine ("系统: {0} | PowerShell: {1}" -f $osVer, $psVer) -Color DarkGray
    Write-ColorLine ("检测范围: {0} | UTC: {1} | 模式: {2}" -f $Target, $utcNow, $redactLabel) -Color DarkGray
    Write-Host ''
    Write-ColorLine '[体检说明]' -Color Cyan
    Write-Host '  一站式诊断三大 AI 编程终端（Codex CLI / Claude Code / Gemini CLI）的运行环境、'
    Write-Host '  代理继承、环境变量冲突、出口风控、端到端连通性与时钟同步，定位 403/超时/登录失败根因。'
    Write-ColorLine '  判读：[通过] 正常基线 | [警告] 存在冲突或风控隐患 | [失败] 阻断项需先修复' -Color DarkGray
}

function Write-Section {
    param([string]$Index, [string]$Title)
    Write-Host ''
    Write-ColorLine ("[{0}] {1}" -f $Index, $Title) -Color Cyan
    Write-ColorLine '----------------------------------------------------------------------' -Color DarkGray
}

function Write-Ok   { param([string]$m) $script:PassCount++; Write-Host -NoNewline '  '; Write-ColorLine '[通过]' -Color Green -NoNewline; Write-Host (" {0}" -f $m) }
function Write-Warn { param([string]$m) $script:WarnCount++; Write-Host -NoNewline '  '; Write-ColorLine '[警告]' -Color Yellow -NoNewline; Write-Host (" {0}" -f $m) }
function Write-Fail { param([string]$m) $script:FailCount++; Write-Host -NoNewline '  '; Write-ColorLine '[失败]' -Color Red -NoNewline; Write-Host (" {0}" -f $m) }
function Write-Info { param([string]$m) Write-Host -NoNewline '  '; Write-ColorLine '[信息]' -Color DarkGray -NoNewline; Write-Host (" {0}" -f $m) }

function Mask-IpAddress {
    param([string]$Ip)
    if ([string]::IsNullOrWhiteSpace($Ip) -or $Ip -eq 'unknown') { return '未知' }
    if (-not $Redact) { return $Ip }
    if ($Ip -like '*:*') { return ("{0}:****:****" -f (($Ip -split ':')[0])) }
    if ($Ip -match '^(\d{1,3})\.(\d{1,3})\.\d{1,3}\.\d{1,3}$') { return ("{0}.{1}.*.*" -f $Matches[1], $Matches[2]) }
    return $Ip
}

function Sanitize-ProxyUrl {
    param([string]$Url)
    if ([string]::IsNullOrWhiteSpace($Url)) { return '' }
    return ($Url -replace '(://)[^/@]+@', '$1***@')
}

function Mask-Secret {
    param([string]$Val)
    if ([string]::IsNullOrWhiteSpace($Val)) { return '' }
    if ($Val.Length -ge 10) { return ("{0}****... (长度={1})" -f $Val.Substring(0, 7), $Val.Length) }
    return ("**** (长度={0})" -f $Val.Length)
}

function Get-EffectiveProxy {
    foreach ($name in @('HTTPS_PROXY', 'https_proxy', 'HTTP_PROXY', 'http_proxy', 'ALL_PROXY', 'all_proxy')) {
        $v = [Environment]::GetEnvironmentVariable($name)
        if (-not [string]::IsNullOrWhiteSpace($v)) { return $v.Trim() }
    }
    try {
        $inet = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction Stop
        if ($inet.ProxyEnable -eq 1 -and -not [string]::IsNullOrWhiteSpace($inet.ProxyServer)) {
            $srv = $inet.ProxyServer.Trim()
            if ($srv -match 'https=([^;]+)') { $srv = $Matches[1] }
            elseif ($srv -match 'http=([^;]+)') { $srv = $Matches[1] }
            if ($srv -notmatch '^[a-zA-Z]+://') { $srv = "http://$srv" }
            return $srv
        }
    } catch {}
    return $null
}

function Invoke-HttpProbe {
    param(
        [Parameter(Mandatory = $true)][string]$Uri,
        [string]$Method = 'GET',
        [int]$TimeoutSec = 10,
        [string]$ProxyUri = $null
    )
    $result = [PSCustomObject]@{ Success = $false; StatusCode = 0; Content = ''; DateHeader = ''; Error = '' }
    try {
        $req = [System.Net.HttpWebRequest]::Create($Uri)
        $req.Method = $Method
        $req.Timeout = $TimeoutSec * 1000
        $req.ReadWriteTimeout = $TimeoutSec * 1000
        $req.AllowAutoRedirect = $false
        $req.UserAgent = 'ai-cli-env-doctor/1.1.0'
        if (-not [string]::IsNullOrWhiteSpace($ProxyUri)) {
            $parsed = [Uri]$ProxyUri
            $wp = New-Object System.Net.WebProxy($parsed.GetLeftPart([System.UriPartial]::Authority))
            if (-not [string]::IsNullOrEmpty($parsed.UserInfo)) {
                $parts = $parsed.UserInfo -split ':', 2
                $u = [Uri]::UnescapeDataString($parts[0])
                $p = if ($parts.Count -gt 1) { [Uri]::UnescapeDataString($parts[1]) } else { '' }
                $wp.Credentials = New-Object System.Net.NetworkCredential($u, $p)
            }
            $req.Proxy = $wp
        }
        $resp = $req.GetResponse()
        try {
            $result.Success = $true
            $result.StatusCode = [int]$resp.StatusCode
            if ($resp.Headers['Date']) { $result.DateHeader = $resp.Headers['Date'] }
            if ($Method -ne 'HEAD') {
                $s = $resp.GetResponseStream()
                if ($s) { $r = New-Object System.IO.StreamReader($s); $result.Content = $r.ReadToEnd(); $r.Close() }
            }
        } finally { $resp.Close() }
    } catch [System.Net.WebException] {
        $result.Error = $_.Exception.Message
        $er = $_.Exception.Response
        if ($er) {
            try {
                $result.StatusCode = [int]$er.StatusCode
                if ($er.Headers['Date']) { $result.DateHeader = $er.Headers['Date'] }
                $er.Close()
            } catch {}
        }
    } catch {
        $result.Error = $_.Exception.Message
    }
    return $result
}

function Open-BrowserUrl {
    param([string]$Url, [string]$Label)
    try {
        Start-Process $Url | Out-Null
        Write-ColorLine ("  -> 已在默认浏览器打开 {0}: {1}" -f $Label, $Url) -Color Green
    } catch {
        Write-ColorLine ("  -> 自动打开浏览器失败，请手动复制访问: {0}" -f $Url) -Color Yellow
    }
}

function Show-InteractiveMenu {
    $isInteractive = (-not $NoPause) -and [Environment]::UserInteractive
    if ($isInteractive) {
        try { if ([Console]::IsInputRedirected) { $isInteractive = $false } } catch {}
    }

    Write-Host ''
    if ($Redact) {
        if ($isInteractive) {
            Write-ColorLine '当前处于脱敏模式（-Redact），已自动隐藏真实 IP、代理凭据与外部扩展链接。' -Color DarkGray
            Write-ColorLine '按 Enter 键关闭窗口... (自动化调用可加 -NoPause 跳过停留)' -Color Cyan
            try { $null = Read-Host } catch {}
        }
        return
    }

    Write-ColorLine '----------------------------------------------------------------------' -Color DarkGray
    Write-ColorLine '[一键快捷跳转]（按对应 CLI 场景输入序号在浏览器打开）' -Color Cyan
    Write-Host '  [1] AI 福利站：Codex / Claude / Gemini 免费图文教程 : gptwelfare.com/'
    Write-Host '  [2] Codex 单次接码·渠道2（过 add-phone 手机验证）   : goodshopit.online/products/codex-phone-once-channel-2'
    Write-Host '  [3] ChatGPT Plus 本人直充（含 Codex 配额·免密码）   : goodshopit.online/products/goodshop-gpt-plus-direct'
    Write-Host '  [4] Gemini 日区本人直充（免学生证·正价现货）        : goodshopit.online/products/google-ai-jp'
    Write-Host '  [5] Google 一次性短信接码（过 Google 手机验证）     : goodshopit.online/products/goodshop-google-sms-once'
    Write-Host '  [6] Claude 充值专区（Pro / API 方案核对）           : goodshopit.online/categories/claude-recharge'
    Write-Host ("  [7] Codex 7 项深度登录与手机验证排查工具            : {0}" -f $script:CodexGuideUrl)
    if ($isInteractive) {
        Write-ColorLine '  [Enter] 直接关闭当前窗口' -Color DarkGray
    }
    Write-ColorLine '----------------------------------------------------------------------' -Color DarkGray

    if (-not $isInteractive) { return }

    while ($true) {
        try { $choice = Read-Host '请输入 1~7 一键跳转浏览器，或直接按 Enter 退出' } catch { break }
        if ([string]::IsNullOrWhiteSpace($choice)) { break }
        switch ($choice.Trim().ToLowerInvariant()) {
            '1' { Open-BrowserUrl -Url $script:WelfareHomeUrl -Label 'AI 福利站免费图文教程' }
            '2' { Open-BrowserUrl -Url $script:CodexSmsUrl -Label 'Codex 单次接码·渠道2' }
            '3' { Open-BrowserUrl -Url $script:GptPlusUrl -Label 'ChatGPT Plus 本人直充' }
            '4' { Open-BrowserUrl -Url $script:GeminiJpUrl -Label 'Gemini 日区本人直充' }
            '5' { Open-BrowserUrl -Url $script:GoogleSmsUrl -Label 'Google 一次性短信接码' }
            '6' { Open-BrowserUrl -Url $script:ClaudeCatUrl -Label 'Claude 充值专区' }
            '7' { Open-BrowserUrl -Url $script:CodexGuideUrl -Label 'Codex 7 项深度排错工具' }
            'q' { return }
            '0' { return }
            default { Write-ColorLine '  输入无效，请输入 1~7，或直接按 Enter 键关闭窗口。' -Color Yellow }
        }
    }
}

$script:EffectiveProxy = Get-EffectiveProxy
$script:CurlPath = $null
$curlCmd = Get-Command 'curl.exe' -ErrorAction SilentlyContinue
if ($curlCmd) { $script:CurlPath = $curlCmd.Source }

Write-Banner

# ==============================================================================
# [1/7] 运行时与三大 AI CLI 安装检测
# ==============================================================================
Write-Section '1/7' 'Node.js 运行时与 CLI 安装状态'

$nodeCmd = Get-Command 'node' -ErrorAction SilentlyContinue
if ($nodeCmd) {
    $nodeVerRaw = (& $nodeCmd.Source -v 2>$null | Select-Object -First 1)
    if ($nodeVerRaw -match '^v(\d+)\.') {
        $major = [int]$Matches[1]
        if ($major -ge 20) {
            Write-Ok ("Node.js 版本满足全系列 CLI 要求: {0}" -f $nodeVerRaw)
        } elseif ($major -ge 18) {
            Write-Warn ("Node.js 版本为 {0}（满足 Claude Code/Codex，但 Gemini CLI 建议 v20+）" -f $nodeVerRaw)
            Add-FixHint '【升级 Node.js】建议将 Node.js 升级到 v20 LTS 或更高版本，确保 Gemini CLI / Codex CLI 完整兼容。'
        } else {
            Write-Fail ("Node.js 版本过低 ({0})，三大 AI CLI 均需 Node.js v18/v20+" -f $nodeVerRaw)
            Add-FixHint '【升级 Node.js】请安装 Node.js v20+ LTS（推荐 nvm-windows 或官网 LTS 安装包）。'
        }
    } else {
        Write-Info ("已检测到 node: {0}" -f $nodeCmd.Source)
    }
} else {
    Write-Warn '未检测到 Node.js（使用原生安装脚本的 Claude Code 不依赖 Node，但 Codex/Gemini CLI 需要 Node.js v20+）'
}

if ($script:CheckCodex) {
    $c = Get-Command 'codex' -ErrorAction SilentlyContinue
    if ($c) {
        $v = (& $c.Source --version 2>$null | Select-Object -First 1)
        Write-Ok ("Codex CLI 已安装: {0} ({1})" -f $c.Source, $(if ($v) { $v } else { '未知版本' }))
    } else {
        Write-Info 'Codex CLI 未安装（安装命令: npm i -g @openai/codex 或官方 install.ps1）'
    }
}

if ($script:CheckClaude) {
    $c = Get-Command 'claude' -ErrorAction SilentlyContinue
    if ($c) {
        $v = (& $c.Source --version 2>$null | Select-Object -First 1)
        Write-Ok ("Claude Code CLI 已安装: {0} ({1})" -f $c.Source, $(if ($v) { $v } else { '未知版本' }))
    } else {
        Write-Info 'Claude Code 未安装（官方原生安装: irm https://claude.ai/install.ps1 | iex）'
    }
}

if ($script:CheckGemini) {
    $c = Get-Command 'gemini' -ErrorAction SilentlyContinue
    if ($c) {
        $v = (& $c.Source --version 2>$null | Select-Object -First 1)
        Write-Ok ("Gemini CLI 已安装: {0} ({1})" -f $c.Source, $(if ($v) { $v } else { '未知版本' }))
    } else {
        Write-Info 'Gemini CLI 未安装（安装命令: npm i -g @google/gemini-cli）'
    }
}

# ==============================================================================
# [2/7] 代理与终端继承检测
# ==============================================================================
Write-Section '2/7' '代理配置与终端继承检测'

$shellProxyActive = $false
foreach ($varName in @('HTTP_PROXY', 'HTTPS_PROXY', 'ALL_PROXY')) {
    $val = [Environment]::GetEnvironmentVariable($varName)
    if (-not [string]::IsNullOrWhiteSpace($val)) {
        $shellProxyActive = $true
        Write-Info ("终端环境变量 {0}={1}" -f $varName, (Sanitize-ProxyUrl $val))
    }
}

$winProxyEnabled = $false
try {
    $inetSettings = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction Stop
    if ($inetSettings.ProxyEnable -eq 1 -and -not [string]::IsNullOrWhiteSpace($inetSettings.ProxyServer)) {
        $winProxyEnabled = $true
        Write-Info ("Windows 系统代理 (WinINET): {0}" -f (Sanitize-ProxyUrl $inetSettings.ProxyServer))
    }
} catch {}

if ($shellProxyActive) {
    $noProxyVal = [Environment]::GetEnvironmentVariable('NO_PROXY')
    if ([string]::IsNullOrWhiteSpace($noProxyVal)) { $noProxyVal = [Environment]::GetEnvironmentVariable('no_proxy') }
    if ($noProxyVal -and ($noProxyVal -like '*localhost*') -and ($noProxyVal -like '*127.0.0.1*')) {
        Write-Ok 'NO_PROXY 已放行本机回环地址（防止 OAuth 本地回调超时/Connection Refused）'
    } else {
        Write-Warn '已配置终端代理，但 NO_PROXY 未放行 localhost / 127.0.0.1'
        Add-FixHint '【放行本地回调】执行：$env:NO_PROXY = "localhost,127.0.0.1,::1"，防止 Codex/Claude/Gemini 浏览器登录后终端卡死。'
    }
} elseif ($winProxyEnabled) {
    Write-Warn 'Windows 系统代理已开启，但终端未继承 HTTP_PROXY/HTTPS_PROXY（未开 TUN 模式时极易触发 Claude 403 / Gemini ETIMEDOUT）'
    Add-FixHint ('【解决终端不走代理】推荐开启代理客户端 TUN / 虚拟网卡模式；或在当前终端执行：$env:HTTP_PROXY="{0}"; $env:HTTPS_PROXY="{0}"; $env:NO_PROXY="localhost,127.0.0.1,::1"' -f (Sanitize-ProxyUrl $script:EffectiveProxy))
} else {
    Write-Info '未设置终端或系统代理变量（当前依赖系统 TUN 模式或直连网络）'
}

# ==============================================================================
# [3/7] 环境变量冲突与本地配置检测
# ==============================================================================
Write-Section '3/7' '环境变量冲突、端口占用与本地凭证检查'

if ($script:CheckCodex) {
    $oKey = [Environment]::GetEnvironmentVariable('OPENAI_API_KEY')
    $oBase = [Environment]::GetEnvironmentVariable('OPENAI_BASE_URL')
    $codexAuth = Join-Path $HOME '.codex\auth.json'
    if (-not [string]::IsNullOrWhiteSpace($oKey) -and (Test-Path $codexAuth)) {
        Write-Warn ("Codex 冲突预警：同时存在 OPENAI_API_KEY ({0}) 与 ~/.codex/auth.json，订阅账号极易误报 insufficient_quota" -f (Mask-Secret $oKey))
        Add-FixHint '【解决 Codex 计费冲突】若打算使用 ChatGPT Plus/Pro 订阅登录，请先清理环境变量：Remove-Item Env:OPENAI_API_KEY'
    } elseif (-not [string]::IsNullOrWhiteSpace($oKey)) {
        Write-Info ("Codex API Key 模式已配置: OPENAI_API_KEY={0}" -f (Mask-Secret $oKey))
    } elseif (Test-Path $codexAuth) {
        Write-Info '检测到 ~/.codex/auth.json（OAuth 登录态缓存）'
    } else {
        Write-Ok 'Codex 本地凭证目录干净，无环境变量冲突'
    }
    if (-not [string]::IsNullOrWhiteSpace($oBase)) { Write-Info ("OPENAI_BASE_URL={0}" -f $oBase) }

    # 检查 1455 端口占用
    try {
        $port1455 = Get-NetTCPConnection -LocalPort 1455 -State Listen -ErrorAction SilentlyContinue
        if ($port1455) {
            $pids = ($port1455 | Select-Object -ExpandProperty OwningProcess -Unique) -join ', '
            Write-Warn ("本地 OAuth 回调端口 1455 已被占用（PID: {0}），Codex 登录可能报 Address already in use" -f $pids)
            Add-FixHint ("【释放 1455 端口】结束占用进程（PID: {0}），或改用设备码登录：codex login --device-auth" -f $pids)
        } else {
            Write-Ok 'Codex 回调端口 localhost:1455 空闲可用'
        }
    } catch {}
}

if ($script:CheckClaude) {
    $aKey = [Environment]::GetEnvironmentVariable('ANTHROPIC_API_KEY')
    $aTok = [Environment]::GetEnvironmentVariable('ANTHROPIC_AUTH_TOKEN')
    $aBase = [Environment]::GetEnvironmentVariable('ANTHROPIC_BASE_URL')
    if (-not [string]::IsNullOrWhiteSpace($aKey)) {
        Write-Warn ("检测到 ANTHROPIC_API_KEY={0}（若使用 Claude Pro/Max 账号登录，残留 Key 会覆盖订阅态）" -f (Mask-Secret $aKey))
        Add-FixHint '【排查 Claude Key 冲突】使用官方 Pro/Max 订阅时请清理残留 Key：Remove-Item Env:ANTHROPIC_API_KEY；若用中转 API 网关则可忽略。'
    } else {
        Write-Ok 'Claude Code 未检测到冲突的 ANTHROPIC_API_KEY 残留'
    }
    if (-not [string]::IsNullOrWhiteSpace($aTok)) { Write-Info ("ANTHROPIC_AUTH_TOKEN={0}" -f (Mask-Secret $aTok)) }
    if (-not [string]::IsNullOrWhiteSpace($aBase)) { Write-Info ("Claude 自定义网关 ANTHROPIC_BASE_URL={0}" -f $aBase) }
}

if ($script:CheckGemini) {
    $gKey = [Environment]::GetEnvironmentVariable('GEMINI_API_KEY')
    $gProj = [Environment]::GetEnvironmentVariable('GOOGLE_CLOUD_PROJECT')
    if (-not [string]::IsNullOrWhiteSpace($gKey)) {
        Write-Info ("已配置 GEMINI_API_KEY={0}（AI Studio API Key 模式）" -f (Mask-Secret $gKey))
    } else {
        Write-Info '未配置 GEMINI_API_KEY（将使用 Google 账号 OAuth 交互登录）'
    }
    if (-not [string]::IsNullOrWhiteSpace($gProj)) {
        Write-Info ("GOOGLE_CLOUD_PROJECT={0}" -f $gProj)
    } else {
        Write-Info '未配置 GOOGLE_CLOUD_PROJECT（若使用 Workspace/Code Assist 报 403/missing project 时需设置此变量）'
    }
}

# ==============================================================================
# [4/7] 出口 IPv4、归属地与高危 ASN 检测
# ==============================================================================
Write-Section '4/7' '出口 IPv4、归属地与 ASN 风控评估'

$outIp = ''
$outCountry = ''
$ipInfoRaw = ''
if ($script:CurlPath) {
    $cArgs = @('-4', '-s', '--max-time', '10')
    if ($script:EffectiveProxy) { $cArgs += @('--proxy', $script:EffectiveProxy) }
    $cArgs += 'https://ipinfo.io/json'
    $ipInfoRaw = (& $script:CurlPath @cArgs 2>$null) -join "`n"
}
if ([string]::IsNullOrWhiteSpace($ipInfoRaw)) {
    $p = Invoke-HttpProbe -Uri 'https://ipinfo.io/json' -TimeoutSec 10 -ProxyUri $script:EffectiveProxy
    if ($p.Success) { $ipInfoRaw = $p.Content }
}

if ([string]::IsNullOrWhiteSpace($ipInfoRaw)) {
    Write-Fail '无法访问 ipinfo.io 获取出口 IP（终端网络或代理不可用）'
    Add-FixHint '【修复终端出网】确认本地代理在线，并开启 TUN 模式或导出 HTTPS_PROXY 后重新运行体检。'
} else {
    $ipData = $null
    try { $ipData = $ipInfoRaw | ConvertFrom-Json } catch {}
    if ($ipData) {
        $outIp = if ($ipData.PSObject.Properties['ip']) { [string]$ipData.ip } else { '' }
        $outCountry = if ($ipData.PSObject.Properties['country']) { [string]$ipData.country } else { '' }
        $outRegion = if ($ipData.PSObject.Properties['region']) { [string]$ipData.region } else { '' }
        $outOrg = if ($ipData.PSObject.Properties['org']) { [string]$ipData.org } else { '' }

        Write-Info ("出口 IP  : {0}" -f (Mask-IpAddress $outIp))
        Write-Info ("归属地区 : {0} ({1})" -f ($(if ($outCountry) { $outCountry } else { '未知' }), $(if ($outRegion) { $outRegion } else { '未知' })))
        Write-Info ("运营商   : {0}" -f $(if ($outOrg) { $outOrg } else { '未知' }))

        $blocked = @('CN', 'HK', 'MO', 'RU', 'BY', 'IR', 'KP', 'SY', 'CU')
        if ([string]::IsNullOrWhiteSpace($outCountry)) {
            Write-Warn '未能识别出口国家代码'
        } elseif ($blocked -contains $outCountry.ToUpperInvariant()) {
            Write-Fail ("当前地区 '{0}' 属于 OpenAI / Anthropic / Google AI 受限区，极易秒报 403 或 unsupported_country" -f $outCountry)
            Add-FixHint ("【切换受支持地区】当前出口地区为 {0}，请切换至美国 (US)、日本 (JP)、新加坡 (SG) 或英国 (UK) 等受支持节点。" -f $outCountry)
        } else {
            Write-Ok ("出口地区 '{0}' 位于主流 AI 服务支持区" -f $outCountry)
        }

        $dcPattern = 'amazon|aws|google|digitalocean|vultr|linode|akamai|ovh|hetzner|oracle|alibaba|tencent|microsoft|azure|choopa|m247|datacamp'
        if ($outOrg -and ($outOrg -match $dcPattern)) {
            Write-Warn ("检测到数据中心/云厂商机房 ASN ({0})，易触发 Claude 403 / Codex 强制手机验证" -f $outOrg)
            Add-FixHint '【降低 IP 风控】机房共享 IP 易触发风控拦截，建议切换纯净住宅/原生 ISP 节点。'
        } else {
            Write-Ok '运营商 ASN 未命中常见高危共享机房特征'
        }
    }
}

# ==============================================================================
# [5/7] IPv6 双栈泄漏检测
# ==============================================================================
Write-Section '5/7' 'IPv6 双栈泄漏检测'

$ipv6Out = ''
if ($script:CurlPath) {
    $ipv6Out = ((& $script:CurlPath -6 -s --max-time 3 https://api64.ipify.org 2>$null) -join '').Trim()
}
if (-not [string]::IsNullOrWhiteSpace($ipv6Out) -and ($ipv6Out -like '*:*')) {
    Write-Warn ("检测到直连 IPv6 出口流量活跃: {0}（易与 IPv4 代理产生归属地冲突）" -f (Mask-IpAddress $ipv6Out))
    Add-FixHint '【关闭 IPv6 泄漏】在 Windows 网卡属性中取消勾选 TCP/IPv6，或在代理软件中禁用 IPv6 直连。'
} else {
    Write-Ok '未检测到本机 IPv6 双栈泄漏'
}

# ==============================================================================
# [6/7] 三大 AI 服务端点连通性与路由一致性检测
# ==============================================================================
Write-Section '6/7' 'AI 服务端点连通性与 WAF / 路由检测'

$lastDateHeader = ''

if ($script:CheckCodex) {
    $cfProbe = Invoke-HttpProbe -Uri 'https://chatgpt.com/cdn-cgi/trace' -TimeoutSec 10 -ProxyUri $script:EffectiveProxy
    if ($cfProbe.Success -and -not [string]::IsNullOrWhiteSpace($cfProbe.Content)) {
        if ($cfProbe.DateHeader) { $lastDateHeader = $cfProbe.DateHeader }
        $cfMap = @{}
        foreach ($line in ($cfProbe.Content -split "`r?`n")) {
            if ($line -match '^([^=]+)=(.*)$') { $cfMap[$Matches[1]] = $Matches[2] }
        }
        $cfIp = if ($cfMap.ContainsKey('ip')) { $cfMap['ip'] } else { '' }
        $cfLoc = if ($cfMap.ContainsKey('loc')) { $cfMap['loc'] } else { '?' }
        $cfColo = if ($cfMap.ContainsKey('colo')) { $cfMap['colo'] } else { '?' }
        Write-Ok ("OpenAI/ChatGPT 边缘连通正常（机房={0}，识别地区={1}，出口={2}）" -f $cfColo, $cfLoc, (Mask-IpAddress $cfIp))
        if (-not [string]::IsNullOrWhiteSpace($outIp) -and -not [string]::IsNullOrWhiteSpace($cfIp) -and ($outIp -ne $cfIp)) {
            Write-Warn '检测到 OpenAI 路由分流（ipinfo 出口 IP 与 chatgpt.com 边缘 IP 不一致）'
            Add-FixHint '【统一 OpenAI 路由】将 openai.com / chatgpt.com / auth.openai.com 锁定到同一节点，并关闭代理出口 IPv6。'
        }
    } else {
        Write-Fail '无法连通 chatgpt.com 边缘网关（TLS 被阻断或超时）'
        Add-FixHint '【修复 OpenAI 访问】更换支持 OpenAI 解锁的节点，并检查代理规则。'
    }

    $oaAuth = Invoke-HttpProbe -Uri 'https://auth.openai.com/' -TimeoutSec 10 -ProxyUri $script:EffectiveProxy
    if ($oaAuth.DateHeader) { $lastDateHeader = $oaAuth.DateHeader }
    if ($oaAuth.StatusCode -in @(200, 301, 302, 307, 308, 404)) {
        Write-Ok ("Codex 鉴权端点 auth.openai.com 连通正常（HTTP {0}）" -f $oaAuth.StatusCode)
    } elseif ($oaAuth.StatusCode -eq 403) {
        Write-Warn 'Codex 鉴权端点 auth.openai.com 返回 HTTP 403（IP 触发 WAF 拦截）'
        Add-FixHint '【解决 Codex 403】更换更纯净节点后重试，或使用 printenv OPENAI_API_KEY | codex login --with-api-key。'
    } else {
        Write-Fail ("Codex 鉴权端点 auth.openai.com 不可达（HTTP {0:D3}）" -f $oaAuth.StatusCode)
    }
}

if ($script:CheckClaude) {
    $clApi = Invoke-HttpProbe -Uri 'https://api.anthropic.com/' -TimeoutSec 10 -ProxyUri $script:EffectiveProxy
    if ($clApi.DateHeader -and -not $lastDateHeader) { $lastDateHeader = $clApi.DateHeader }
    if ($clApi.StatusCode -in @(200, 301, 302, 401, 404, 405)) {
        Write-Ok ("Claude API 端点 api.anthropic.com 连通正常（HTTP {0}）" -f $clApi.StatusCode)
    } elseif ($clApi.StatusCode -eq 403) {
        Write-Warn 'Claude API 端点 api.anthropic.com 返回 HTTP 403（当前地区或 IP 被风控拒绝）'
        Add-FixHint '【解决 Claude Code 403】切换美/日/英等纯净住宅节点，或通过 ANTHROPIC_BASE_URL + ANTHROPIC_AUTH_TOKEN 接入兼容 API 网关。'
    } else {
        Write-Fail ("Claude API 端点 api.anthropic.com 不可达（HTTP {0:D3}）" -f $clApi.StatusCode)
        Add-FixHint '【修复 Claude 访问】确认代理规则已包含 anthropic.com 与 claude.ai 全域名。'
    }

    $clWeb = Invoke-HttpProbe -Uri 'https://claude.ai/cdn-cgi/trace' -TimeoutSec 10 -ProxyUri $script:EffectiveProxy
    if ($clWeb.Success -and -not [string]::IsNullOrWhiteSpace($clWeb.Content)) {
        $clMap = @{}
        foreach ($line in ($clWeb.Content -split "`r?`n")) {
            if ($line -match '^([^=]+)=(.*)$') { $clMap[$Matches[1]] = $Matches[2] }
        }
        $clLoc = if ($clMap.ContainsKey('loc')) { $clMap['loc'] } else { '?' }
        $clColo = if ($clMap.ContainsKey('colo')) { $clMap['colo'] } else { '?' }
        Write-Ok ("Claude 网页登录边缘 claude.ai 连通正常（机房={0}，识别地区={1}）" -f $clColo, $clLoc)
    } else {
        Write-Warn 'claude.ai 边缘探测失败或超时（可能导致 claude /login 授权卡住）'
    }
}

if ($script:CheckGemini) {
    $gmApi = Invoke-HttpProbe -Uri 'https://generativelanguage.googleapis.com/' -TimeoutSec 10 -ProxyUri $script:EffectiveProxy
    if ($gmApi.DateHeader -and -not $lastDateHeader) { $lastDateHeader = $gmApi.DateHeader }
    if ($gmApi.StatusCode -in @(200, 301, 302, 400, 401, 403, 404)) {
        if ($gmApi.StatusCode -eq 403) {
            Write-Warn 'Gemini API 端点返回 HTTP 403（端点可达但需检查地区支持或 GOOGLE_CLOUD_PROJECT 权限）'
        } else {
            Write-Ok ("Gemini API 端点 generativelanguage.googleapis.com 连通正常（HTTP {0}）" -f $gmApi.StatusCode)
        }
    } else {
        Write-Fail ("Gemini API 端点不可达（HTTP {0:D3}，会导致 Gemini CLI 报 AggregateError [ETIMEDOUT]）" -f $gmApi.StatusCode)
        Add-FixHint '【解决 Gemini CLI ETIMEDOUT】开启代理 TUN 模式，或在终端显式设置 HTTPS_PROXY 后运行 gemini -d 查看详细日志。'
    }
}

# ==============================================================================
# [7/7] 系统时钟偏移检测（NTP / OAuth / JWT）
# ==============================================================================
Write-Section '7/7' '系统时钟偏移检测（NTP / OAuth 校验）'

if ([string]::IsNullOrWhiteSpace($lastDateHeader)) {
    $dp = Invoke-HttpProbe -Uri 'https://api.openai.com' -Method 'HEAD' -TimeoutSec 8 -ProxyUri $script:EffectiveProxy
    $lastDateHeader = $dp.DateHeader
}

if ([string]::IsNullOrWhiteSpace($lastDateHeader)) {
    Write-Warn '未能获取到远端 HTTP Date 时间头，请手动确认系统时钟准确'
} else {
    try {
        $remoteUtc = [DateTimeOffset]::Parse($lastDateHeader, [System.Globalization.CultureInfo]::InvariantCulture).ToUniversalTime()
        $absDiff = [int][Math]::Round([Math]::Abs(([DateTimeOffset]::UtcNow - $remoteUtc).TotalSeconds))
        if ($absDiff -le 30) {
            Write-Ok ("系统时钟与服务端同步正常（误差: {0} 秒）" -f $absDiff)
        } else {
            Write-Fail ("系统时钟偏差达 {0} 秒（>30 秒），OAuth / JWT 登录校验将失败！" -f $absDiff)
            Add-FixHint '【校准系统时间】打开 Windows「设置 -> 时间和语言 -> 日期和时间」，开启自动设置时间并点击「立即同步」。'
        }
    } catch {
        Write-Info ("远端 UTC 时间: {0}" -f $lastDateHeader)
    }
}

# ==============================================================================
# 诊断汇总与修复建议
# ==============================================================================
Write-Host ''
Write-ColorLine '======================================================================' -Color Cyan
Write-Host -NoNewline '体检汇总：'
Write-ColorLine ("{0} 通过" -f $script:PassCount) -Color Green -NoNewline
Write-Host -NoNewline ' | '
Write-ColorLine ("{0} 警告" -f $script:WarnCount) -Color Yellow -NoNewline
Write-Host -NoNewline ' | '
Write-ColorLine ("{0} 失败" -f $script:FailCount) -Color Red
Write-ColorLine '======================================================================' -Color Cyan

$exitCode = 0
if ($script:FailCount -gt 0) {
    Write-ColorLine '[结论] ' -Color Red -NoNewline
    Write-Host '存在阻断项，请优先修复上方 [失败] 项再重新登录对应 AI CLI。'
    $exitCode = 2
} elseif ($script:WarnCount -gt 0) {
    Write-ColorLine '[结论] ' -Color Yellow -NoNewline
    Write-Host '基础连通可用，但存在 [警告] 项（可能引发 403、代理分流或登录掉线），建议按下方指引优化。'
    $exitCode = 0
} else {
    Write-ColorLine '[结论] ' -Color Green -NoNewline
    Write-Host '当前环境达到低风控稳定基线，可顺畅运行 Codex / Claude Code / Gemini CLI！'
    $exitCode = 0
}

if ($script:FixHints.Count -gt 0) {
    Write-Host ''
    Write-ColorLine '[针对性修复方案]' -Color Yellow
    $idx = 1
    foreach ($hint in $script:FixHints) {
        Write-Host ("  {0}. {1}" -f $idx, $hint)
        $idx++
    }
}

Write-Host ''
Write-ColorLine ("项目主页: {0}" -f $script:RepoUrl) -Color DarkGray
Write-ColorLine ("Codex 深度排错: {0}" -f $script:CodexGuideUrl) -Color DarkGray

Show-InteractiveMenu
exit $exitCode
