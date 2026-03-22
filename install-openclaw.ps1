# ============================================================================
#  🦞 OpenClaw 安裝腳本 (Windows PowerShell)
#  給完全不懂技術的人用的一鍵安裝
#
#  用法：
#    irm https://raw.githubusercontent.com/cc77556/chrischen-openclaw-installer/main/install-openclaw.ps1 | iex
#    # 或本地執行：
#    powershell -ExecutionPolicy Bypass -File install-openclaw.ps1
#    powershell -ExecutionPolicy Bypass -File install-openclaw.ps1 -Profile test
# ============================================================================

param(
    [string]$Profile = ""
)

$ErrorActionPreference = "Stop"

# ---------- 顏色輸出 ----------
function Write-Ok   { param([string]$msg) Write-Host "  ✓ $msg" -ForegroundColor Green }
function Write-Info { param([string]$msg) Write-Host "  ℹ $msg" -ForegroundColor Cyan }
function Write-Warn { param([string]$msg) Write-Host "  ⚠ $msg" -ForegroundColor Yellow }
function Write-Fail { param([string]$msg) Write-Host "  ✗ $msg" -ForegroundColor Red }
function Write-Step { param([int]$n, [string]$msg) Write-Host "`n[$n/$TOTAL_STEPS] $msg" -ForegroundColor Cyan }

$TOTAL_STEPS = 7
$ProfileFlag = if ($Profile) { "--profile $Profile" } else { "" }

# ============================================================================
# Step 1: 偵測環境
# ============================================================================
Write-Step 1 "偵測你的作業系統"

$arch = if ([Environment]::Is64BitOperatingSystem) { "x64" } else { "x86" }
$winVer = [System.Environment]::OSVersion.Version
Write-Ok "Windows $($winVer.Major).$($winVer.Minor) ($arch)"

# Check if running as admin
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
    Write-Info "以系統管理員身份執行"
}

# ============================================================================
# Step 2: 檢查套件管理器
# ============================================================================
Write-Step 2 "檢查套件管理器"

$hasWinget = $null -ne (Get-Command winget -ErrorAction SilentlyContinue)
$hasChoco  = $null -ne (Get-Command choco -ErrorAction SilentlyContinue)
$hasScoop  = $null -ne (Get-Command scoop -ErrorAction SilentlyContinue)

if ($hasWinget) {
    Write-Ok "winget 已安裝"
    $pkgManager = "winget"
} elseif ($hasChoco) {
    Write-Ok "Chocolatey 已安裝"
    $pkgManager = "choco"
} elseif ($hasScoop) {
    Write-Ok "Scoop 已安裝"
    $pkgManager = "scoop"
} else {
    Write-Info "沒有找到套件管理器，將直接下載安裝 Node.js"
    $pkgManager = "direct"
}

# ============================================================================
# Step 3: Node.js
# ============================================================================
Write-Step 3 "檢查 Node.js（版本需要 22 以上）"

$needNode = $false
$nodeCmd = Get-Command node -ErrorAction SilentlyContinue

if ($nodeCmd) {
    $nodeVersion = (node --version) -replace '^v', ''
    $nodeMajor = [int]($nodeVersion.Split('.')[0])
    if ($nodeMajor -ge 22) {
        Write-Ok "Node.js 已安裝 (v$nodeVersion)"
    } else {
        Write-Warn "Node.js 版本太舊 (v$nodeVersion)，需要 22 以上"
        $needNode = $true
    }
} else {
    Write-Info "尚未安裝 Node.js"
    $needNode = $true
}

if ($needNode) {
    switch ($pkgManager) {
        "winget" {
            Write-Info "正在用 winget 安裝 Node.js 22..."
            winget install OpenJS.NodeJS.LTS --accept-source-agreements --accept-package-agreements --silent
        }
        "choco" {
            Write-Info "正在用 Chocolatey 安裝 Node.js 22..."
            choco install nodejs-lts -y
        }
        "scoop" {
            Write-Info "正在用 Scoop 安裝 Node.js..."
            scoop install nodejs-lts
        }
        "direct" {
            Write-Info "正在下載 Node.js 22 安裝程式..."
            $nodeUrl = "https://nodejs.org/dist/v22.14.0/node-v22.14.0-x64.msi"
            if ($arch -eq "arm64") {
                $nodeUrl = "https://nodejs.org/dist/v22.14.0/node-v22.14.0-arm64.msi"
            }
            $msiPath = "$env:TEMP\node-install.msi"
            Invoke-WebRequest -Uri $nodeUrl -OutFile $msiPath -UseBasicParsing
            Write-Info "正在安裝 Node.js（可能會跳出安裝視窗）..."
            Start-Process msiexec.exe -ArgumentList "/i `"$msiPath`" /qn" -Wait -NoNewWindow
            Remove-Item $msiPath -ErrorAction SilentlyContinue
        }
    }

    # Refresh PATH
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")

    $nodeCmd = Get-Command node -ErrorAction SilentlyContinue
    if ($nodeCmd) {
        $nodeVersion = (node --version) -replace '^v', ''
        Write-Ok "Node.js v$nodeVersion 安裝完成！"
    } else {
        Write-Fail "Node.js 安裝失敗"
        Write-Fail "請手動安裝 Node.js 22+: https://nodejs.org/"
        Write-Host ""
        Write-Host "  安裝完成後，請關閉並重新開啟 PowerShell，再執行此腳本" -ForegroundColor Yellow
        exit 1
    }
}

# Ensure npm is available
if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
    Write-Fail "找不到 npm，請確認 Node.js 安裝正確"
    Write-Host "  請關閉並重新開啟 PowerShell 後重試" -ForegroundColor Yellow
    exit 1
}

# ============================================================================
# Step 4: OpenClaw
# ============================================================================
Write-Step 4 "安裝 OpenClaw"

$openclawCmd = Get-Command openclaw -ErrorAction SilentlyContinue

if ($openclawCmd) {
    $currentVersion = (openclaw --version 2>&1 | Select-Object -First 1)
    Write-Ok "OpenClaw 已安裝 ($currentVersion)"
    Write-Info "正在檢查更新..."
    npm update -g openclaw 2>$null
} else {
    Write-Info "正在安裝 OpenClaw（可能需要 1~2 分鐘）..."
    npm install -g openclaw@latest

    # Refresh PATH
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")

    $openclawCmd = Get-Command openclaw -ErrorAction SilentlyContinue
    if ($openclawCmd) {
        $currentVersion = (openclaw --version 2>&1 | Select-Object -First 1)
        Write-Ok "OpenClaw $currentVersion 安裝完成！"
    } else {
        Write-Fail "OpenClaw 安裝失敗"
        Write-Fail "請嘗試手動安裝: npm install -g openclaw@latest"
        exit 1
    }
}

# ============================================================================
# Step 5: 設定 AI 模型
# ============================================================================
Write-Step 5 "設定 AI 模型（API Key）"

Write-Host ""
Write-Host "  OpenClaw 需要一個 AI 模型來運作。"
Write-Host "  最推薦的是 Anthropic Claude（比 ChatGPT 更聰明的 AI）。" -ForegroundColor White
Write-Host ""
Write-Host "  如何取得 API Key：" -ForegroundColor White
Write-Host "  1. 前往 https://console.anthropic.com/" -ForegroundColor Cyan
Write-Host "  2. 註冊帳號（或登入）"
Write-Host "  3. 到 API Keys 頁面，點「Create Key」"
Write-Host "  4. 複製產生的 key（sk-ant-api03-... 開頭）"
Write-Host ""
Write-Host "  ⚠ API Key 是付費的，用多少付多少。一般個人使用每月約 `$5~20 美元。" -ForegroundColor Yellow
Write-Host ""
Write-Host "  你也可以選擇其他免費/便宜的模型（Groq、Gemini 等），"
Write-Host "  稍後可以用 openclaw configure --section model 來改。"
Write-Host ""
Write-Host "  請選擇要設定的模型："
Write-Host "  1) Anthropic Claude（推薦，需付費 API Key）" -ForegroundColor White
Write-Host "  2) Google Gemini（有免費額度）" -ForegroundColor White
Write-Host "  3) Groq（免費但較基本）" -ForegroundColor White
Write-Host "  4) 我已經有 Claude CLI（用現有的 claude 指令）" -ForegroundColor White
Write-Host "  5) 先跳過，之後再設定" -ForegroundColor White
Write-Host ""

$modelChoice = Read-Host "  輸入數字 (1-5)"
$authChoice = ""

switch ($modelChoice) {
    "1" {
        Write-Host ""
        $apiKey = Read-Host "  請貼上你的 Anthropic API Key"
        if ($apiKey) {
            $authChoice = "--auth-choice apiKey --anthropic-api-key $apiKey"
            Write-Ok "API Key 已記錄！"
        } else {
            Write-Warn "沒有輸入 Key，跳過模型設定"
        }
    }
    "2" {
        Write-Host ""
        Write-Host "  到 https://aistudio.google.com/apikey 取得免費 API Key" -ForegroundColor Cyan
        $geminiKey = Read-Host "  請貼上你的 Gemini API Key"
        if ($geminiKey) {
            $authChoice = "--auth-choice gemini-api-key --gemini-api-key $geminiKey"
            Write-Ok "Gemini API Key 已記錄！"
        } else {
            Write-Warn "沒有輸入 Key，跳過"
        }
    }
    "3" {
        Write-Host ""
        Write-Host "  到 https://console.groq.com/keys 取得免費 API Key" -ForegroundColor Cyan
        $groqKey = Read-Host "  請貼上你的 Groq API Key"
        if ($groqKey) {
            $authChoice = "--auth-choice custom-api-key --custom-base-url https://api.groq.com/openai/v1 --custom-api-key $groqKey --custom-model-id llama-3.3-70b-versatile --custom-compatibility openai"
            Write-Ok "Groq API Key 已記錄！"
        } else {
            Write-Warn "沒有輸入 Key，跳過"
        }
    }
    "4" {
        if (Get-Command claude -ErrorAction SilentlyContinue) {
            $authChoice = "--auth-choice claude-cli"
            Write-Ok "偵測到 Claude CLI"
        } else {
            Write-Warn "找不到 claude 指令。請先安裝 Claude CLI："
            Write-Info "npm install -g @anthropic-ai/claude-code"
            Write-Warn "跳過模型設定"
        }
    }
    default {
        Write-Info "跳過模型設定（之後用 openclaw configure --section model 來設定）"
    }
}

# ============================================================================
# Step 6: 初始化 + 啟動 Gateway
# ============================================================================
Write-Step 6 "初始化 OpenClaw 並啟動背景服務"

Write-Info "正在執行初始化..."

$onboardCmd = "openclaw $ProfileFlag onboard --install-daemon --mode local --skip-channels --skip-skills --skip-ui --skip-search --non-interactive --accept-risk"

if ($Profile) {
    $testPort = 19789
    $onboardCmd += " --gateway-port $testPort --workspace $env:USERPROFILE\.openclaw-$Profile\workspace"
    Write-Info "測試模式：Gateway 使用 port $testPort"
}

if ($authChoice) {
    $onboardCmd += " $authChoice"
    Write-Info "使用 API Key 進行初始化..."
} else {
    $onboardCmd += " --auth-choice skip"
    Write-Info "初始化中（模型稍後再設定）..."
}

Write-Host ""
Invoke-Expression $onboardCmd

Write-Host ""

# ---------- 啟動 Gateway ----------
Write-Info "正在啟動 Gateway..."

# Windows: use nssm or run as background job
# First try if gateway is already running
$gatewayHealthy = $false
try {
    $null = Invoke-Expression "openclaw $ProfileFlag gateway health" 2>$null
    $gatewayHealthy = $true
} catch {}

if ($gatewayHealthy) {
    Write-Ok "Gateway 已在運行中！"
} else {
    # Start gateway as a background job
    Write-Info "在背景啟動 Gateway..."
    $gatewayCmd = "openclaw $ProfileFlag gateway"
    Start-Process powershell -ArgumentList "-WindowStyle Hidden -Command $gatewayCmd" -WindowStyle Hidden

    Start-Sleep -Seconds 5

    try {
        $null = Invoke-Expression "openclaw $ProfileFlag gateway health" 2>$null
        Write-Ok "Gateway 背景服務已啟動！"
    } catch {
        Write-Warn "Gateway 可能還在啟動中，稍後可用 openclaw gateway health 確認"
    }

    Write-Host ""
    Write-Host "  注意：Gateway 會在新的視窗中背景執行。" -ForegroundColor Yellow
    Write-Host "  如果需要 Gateway 開機自動啟動，可以用 Windows 工作排程器：" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "  方法：" -ForegroundColor White
    Write-Host "  1. 按 Win+R 輸入 taskschd.msc" -ForegroundColor Cyan
    Write-Host "  2. 建立基本工作 → 觸發程序選「登入時」" -ForegroundColor Cyan
    Write-Host "  3. 動作選「啟動程式」→ 程式填 openclaw → 引數填 gateway" -ForegroundColor Cyan
    Write-Host ""
}

# ============================================================================
# Step 7: 驗證
# ============================================================================
Write-Step 7 "驗證安裝結果"

Write-Host ""
$pass = 0
$total = 0

# Check openclaw binary
$total++
if (Get-Command openclaw -ErrorAction SilentlyContinue) {
    Write-Ok "OpenClaw 指令可用"
    $pass++
} else {
    Write-Fail "openclaw 指令找不到"
}

# Check config exists
$total++
if ($Profile) {
    $configDir = "$env:USERPROFILE\.openclaw-$Profile"
} else {
    $configDir = "$env:USERPROFILE\.openclaw"
}

if (Test-Path "$configDir\openclaw.json") {
    Write-Ok "設定檔存在 ($configDir\openclaw.json)"
    $pass++
} else {
    Write-Fail "設定檔不存在"
}

# Check workspace
$total++
if (Test-Path "$configDir\workspace") {
    Write-Ok "工作空間已建立 ($configDir\workspace\)"
    $pass++
} else {
    Write-Fail "工作空間不存在"
}

# Check gateway
$total++
try {
    $null = Invoke-Expression "openclaw $ProfileFlag gateway health" 2>$null
    Write-Ok "Gateway 正常運行中"
    $pass++
} catch {
    Write-Warn "Gateway 未在運行（可執行 openclaw gateway 啟動）"
}

Write-Host ""
Write-Host "  ──────────────────────────────────"
if ($pass -eq $total) {
    Write-Host "  🦞 安裝完成！全部 $pass/$total 項檢查通過" -ForegroundColor Green
} else {
    Write-Host "  🦞 安裝大致完成（$pass/$total 項通過）" -ForegroundColor Yellow
}
Write-Host "  ──────────────────────────────────"

# ---------- 接下來怎麼做 ----------
$agentCmd = "openclaw"
if ($Profile) { $agentCmd = "openclaw --profile $Profile" }

Write-Host ""
Write-Host "  接下來你可以：" -ForegroundColor White
Write-Host ""
Write-Host "  1. 跟 AI 對話（測試）" -ForegroundColor White
Write-Host "     $agentCmd agent -m `"你好，自我介紹一下`"" -ForegroundColor Cyan
Write-Host ""
Write-Host "  2. 連接 Discord / LINE / Telegram" -ForegroundColor White
Write-Host "     $agentCmd configure --section channels" -ForegroundColor Cyan
Write-Host ""
Write-Host "  3. 更改 AI 模型" -ForegroundColor White
Write-Host "     $agentCmd configure --section model" -ForegroundColor Cyan
Write-Host ""
Write-Host "  4. 健康檢查" -ForegroundColor White
Write-Host "     $agentCmd doctor" -ForegroundColor Cyan
Write-Host ""
Write-Host "  5. 查看所有指令" -ForegroundColor White
Write-Host "     $agentCmd --help" -ForegroundColor Cyan
Write-Host ""

if ($Profile) {
    Write-Host "  ⚠ 測試模式提醒：" -ForegroundColor Yellow
    Write-Host "  所有資料都在 $env:USERPROFILE\.openclaw-$Profile\" -ForegroundColor Yellow
    Write-Host "  測完要清除：" -ForegroundColor Yellow
    Write-Host "  Remove-Item -Recurse -Force `"$env:USERPROFILE\.openclaw-$Profile`"" -ForegroundColor Yellow
    Write-Host ""
}

Write-Host "  完整文件： https://docs.openclaw.ai" -ForegroundColor Cyan
Write-Host ""
Write-Host "  祝你用得開心！🦞" -ForegroundColor Green
Write-Host ""
