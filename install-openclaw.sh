#!/usr/bin/env bash
# ============================================================================
#  🦞 OpenClaw 安裝腳本
#  支援 macOS / Linux (Ubuntu/Debian/Fedora/Arch) / Windows WSL2
#  給完全不懂技術的人用的一鍵安裝
#
#  用法：
#    bash install-openclaw.sh                  # 正式安裝
#    bash install-openclaw.sh --profile test   # 測試模式（不影響正式環境）
# ============================================================================

set -euo pipefail

# ---------- 顏色和符號 ----------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

ok()   { echo -e "  ${GREEN}✓${NC} $1"; }
info() { echo -e "  ${BLUE}ℹ${NC} $1"; }
warn() { echo -e "  ${YELLOW}⚠${NC} $1"; }
fail() { echo -e "  ${RED}✗${NC} $1"; }
step() { echo -e "\n${CYAN}${BOLD}[$1/$TOTAL_STEPS]${NC} ${BOLD}$2${NC}"; }

# ---------- 參數解析 ----------
PROFILE=""
PROFILE_FLAG=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --profile)
            PROFILE="$2"
            PROFILE_FLAG="--profile $2"
            shift 2
            ;;
        --help|-h)
            echo "用法: bash install-openclaw.sh [--profile <name>]"
            echo ""
            echo "選項:"
            echo "  --profile <name>  使用獨立的設定目錄 (~/.openclaw-<name>)"
            echo "                    適合測試，不會影響正式環境"
            echo ""
            echo "支援環境: macOS, Linux (Ubuntu/Debian/Fedora/Arch), Windows WSL2"
            echo ""
            echo "範例:"
            echo "  bash install-openclaw.sh                  # 正式安裝"
            echo "  bash install-openclaw.sh --profile test   # 測試模式"
            exit 0
            ;;
        *)
            echo "未知參數: $1（用 --help 查看用法）"
            exit 1
            ;;
    esac
done

TOTAL_STEPS=7

# ============================================================================
# Step 1: 偵測環境
# ============================================================================
step 1 "偵測你的作業系統"

PLATFORM=""       # macos / linux / wsl
DISTRO=""         # ubuntu / debian / fedora / arch / other
PKG_MANAGER=""    # brew / apt / dnf / pacman
DAEMON_TYPE=""    # launchd / systemd
NEED_SUDO=""      # sudo or empty

detect_platform() {
    local uname_s
    uname_s="$(uname -s)"

    case "$uname_s" in
        Darwin)
            PLATFORM="macos"
            PKG_MANAGER="brew"
            DAEMON_TYPE="launchd"
            ;;
        Linux)
            # Check WSL
            if grep -qi "microsoft\|wsl" /proc/version 2>/dev/null; then
                PLATFORM="wsl"
            else
                PLATFORM="linux"
            fi
            DAEMON_TYPE="systemd"

            # Detect distro
            if [[ -f /etc/os-release ]]; then
                # shellcheck disable=SC1091
                source /etc/os-release
                case "$ID" in
                    ubuntu|pop|linuxmint|elementary)
                        DISTRO="ubuntu"
                        PKG_MANAGER="apt"
                        ;;
                    debian|raspbian)
                        DISTRO="debian"
                        PKG_MANAGER="apt"
                        ;;
                    fedora)
                        DISTRO="fedora"
                        PKG_MANAGER="dnf"
                        ;;
                    rhel|centos|rocky|alma)
                        DISTRO="rhel"
                        PKG_MANAGER="dnf"
                        ;;
                    arch|manjaro|endeavouros)
                        DISTRO="arch"
                        PKG_MANAGER="pacman"
                        ;;
                    opensuse*|sles)
                        DISTRO="suse"
                        PKG_MANAGER="zypper"
                        ;;
                    *)
                        DISTRO="other"
                        # Try to guess package manager
                        if command -v apt &>/dev/null; then
                            PKG_MANAGER="apt"
                        elif command -v dnf &>/dev/null; then
                            PKG_MANAGER="dnf"
                        elif command -v pacman &>/dev/null; then
                            PKG_MANAGER="pacman"
                        elif command -v zypper &>/dev/null; then
                            PKG_MANAGER="zypper"
                        else
                            PKG_MANAGER="unknown"
                        fi
                        ;;
                esac
            fi

            # Check if systemd is available (some WSL1 doesn't have it)
            if ! command -v systemctl &>/dev/null; then
                DAEMON_TYPE="none"
            fi
            ;;
        *)
            fail "不支援的作業系統: $uname_s"
            fail "本腳本支援 macOS、Linux 和 Windows WSL2"
            exit 1
            ;;
    esac

    # Check if we need sudo for package installs
    if [[ "$PLATFORM" != "macos" ]] && [[ "$(id -u)" -ne 0 ]]; then
        NEED_SUDO="sudo"
    fi
}

detect_platform

# Display detected environment
case "$PLATFORM" in
    macos)
        local_arch=$(uname -m)
        if [[ "$local_arch" == "arm64" ]]; then
            ok "macOS (Apple Silicon)"
        else
            ok "macOS (Intel)"
        fi
        ;;
    wsl)
        ok "Windows WSL2 — ${DISTRO:-未知發行版} (${PKG_MANAGER})"
        if [[ "$DAEMON_TYPE" == "none" ]]; then
            warn "WSL 沒有 systemd，Gateway 需要手動啟動（稍後會教你）"
        fi
        ;;
    linux)
        ok "Linux — ${DISTRO:-未知發行版} (${PKG_MANAGER})"
        ;;
esac

# ============================================================================
# Step 2: 安裝套件管理器（macOS 才需要）
# ============================================================================
step 2 "檢查套件管理器"

install_homebrew() {
    if command -v brew &>/dev/null; then
        ok "Homebrew 已安裝 ($(brew --version | head -1))"
        return 0
    fi

    info "正在安裝 Homebrew，這可能需要幾分鐘..."
    info "過程中可能會請你輸入電腦密碼（就是你登入 Mac 的密碼）"
    echo ""
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

    # Add brew to PATH for Apple Silicon
    if [[ -f /opt/homebrew/bin/brew ]]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
        local shell_profile=""
        if [[ -f "$HOME/.zshrc" ]]; then
            shell_profile="$HOME/.zshrc"
        elif [[ -f "$HOME/.bash_profile" ]]; then
            shell_profile="$HOME/.bash_profile"
        fi
        if [[ -n "$shell_profile" ]] && ! grep -q 'brew shellenv' "$shell_profile" 2>/dev/null; then
            echo '' >> "$shell_profile"
            echo '# Homebrew' >> "$shell_profile"
            echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "$shell_profile"
            info "已將 Homebrew 加入 $shell_profile"
        fi
    fi

    if command -v brew &>/dev/null; then
        ok "Homebrew 安裝完成！"
    else
        fail "Homebrew 安裝失敗，請到 https://brew.sh 手動安裝後重試"
        exit 1
    fi
}

check_linux_pkg_manager() {
    case "$PKG_MANAGER" in
        apt)
            ok "套件管理器: apt (${DISTRO})"
            info "更新套件列表..."
            $NEED_SUDO apt update -qq 2>/dev/null
            ;;
        dnf)
            ok "套件管理器: dnf (${DISTRO})"
            ;;
        pacman)
            ok "套件管理器: pacman (${DISTRO})"
            info "同步套件資料庫..."
            $NEED_SUDO pacman -Sy --noconfirm 2>/dev/null
            ;;
        zypper)
            ok "套件管理器: zypper (${DISTRO})"
            ;;
        unknown)
            fail "找不到支援的套件管理器"
            fail "請手動安裝 Node.js 22+ 後重試"
            exit 1
            ;;
    esac
}

case "$PLATFORM" in
    macos)  install_homebrew ;;
    *)      check_linux_pkg_manager ;;
esac

# ============================================================================
# Step 3: Node.js
# ============================================================================
step 3 "檢查 Node.js（版本需要 22 以上）"

NEED_NODE=false

if command -v node &>/dev/null; then
    NODE_VERSION=$(node --version | sed 's/v//')
    NODE_MAJOR=$(echo "$NODE_VERSION" | cut -d. -f1)
    if [[ "$NODE_MAJOR" -ge 22 ]]; then
        ok "Node.js 已安裝 (v${NODE_VERSION})"
    else
        warn "Node.js 版本太舊 (v${NODE_VERSION})，需要 22 以上"
        NEED_NODE=true
    fi
else
    info "尚未安裝 Node.js"
    NEED_NODE=true
fi

install_node_macos() {
    info "正在用 Homebrew 安裝 Node.js 22..."
    brew install node@22
    brew link --overwrite node@22 2>/dev/null || true
}

install_node_apt() {
    info "正在安裝 Node.js 22（透過 NodeSource）..."
    # Install prerequisites
    $NEED_SUDO apt install -y -qq ca-certificates curl gnupg 2>/dev/null
    # Add NodeSource repo
    curl -fsSL https://deb.nodesource.com/setup_22.x | $NEED_SUDO -E bash - 2>/dev/null
    $NEED_SUDO apt install -y -qq nodejs 2>/dev/null
}

install_node_dnf() {
    info "正在安裝 Node.js 22（透過 NodeSource）..."
    curl -fsSL https://rpm.nodesource.com/setup_22.x | $NEED_SUDO bash - 2>/dev/null
    $NEED_SUDO dnf install -y nodejs 2>/dev/null
}

install_node_pacman() {
    info "正在用 pacman 安裝 Node.js..."
    $NEED_SUDO pacman -S --noconfirm nodejs npm 2>/dev/null
}

install_node_zypper() {
    info "正在用 zypper 安裝 Node.js 22..."
    $NEED_SUDO zypper install -y nodejs22 npm22 2>/dev/null || \
    $NEED_SUDO zypper install -y nodejs npm 2>/dev/null
}

if [[ "$NEED_NODE" == true ]]; then
    case "$PKG_MANAGER" in
        brew)    install_node_macos ;;
        apt)     install_node_apt ;;
        dnf)     install_node_dnf ;;
        pacman)  install_node_pacman ;;
        zypper)  install_node_zypper ;;
    esac

    # Verify
    if command -v node &>/dev/null; then
        NODE_VERSION=$(node --version | sed 's/v//')
        NODE_MAJOR=$(echo "$NODE_VERSION" | cut -d. -f1)
        if [[ "$NODE_MAJOR" -ge 22 ]]; then
            ok "Node.js v${NODE_VERSION} 安裝完成！"
        else
            warn "安裝的版本 (v${NODE_VERSION}) 不夠新，嘗試用 nvm 安裝..."
            # Fallback to nvm
            curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
            export NVM_DIR="$HOME/.nvm"
            # shellcheck disable=SC1091
            [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
            nvm install 22
            nvm use 22
            NODE_VERSION=$(node --version | sed 's/v//')
            ok "Node.js v${NODE_VERSION} 安裝完成（透過 nvm）！"
        fi
    else
        fail "Node.js 安裝失敗"
        fail "請手動安裝 Node.js 22+: https://nodejs.org/"
        exit 1
    fi
fi

# Ensure npm is available
if ! command -v npm &>/dev/null; then
    fail "找不到 npm，請確認 Node.js 安裝正確"
    exit 1
fi

# ============================================================================
# Step 4: OpenClaw
# ============================================================================
step 4 "安裝 OpenClaw"

if command -v openclaw &>/dev/null; then
    CURRENT_VERSION=$(openclaw --version 2>&1 | head -1)
    ok "OpenClaw 已安裝 (${CURRENT_VERSION})"
    info "正在檢查更新..."
    npm update -g openclaw 2>/dev/null || true
else
    info "正在安裝 OpenClaw（可能需要 1~2 分鐘）..."

    # On Linux, global npm might need sudo or prefix config
    if [[ "$PLATFORM" != "macos" ]]; then
        # Try without sudo first (nvm users don't need it)
        if npm install -g openclaw@latest 2>/dev/null; then
            : # success
        else
            info "需要較高權限來安裝全域套件..."
            $NEED_SUDO npm install -g openclaw@latest
        fi
    else
        npm install -g openclaw@latest
    fi

    if command -v openclaw &>/dev/null; then
        CURRENT_VERSION=$(openclaw --version 2>&1 | head -1)
        ok "OpenClaw ${CURRENT_VERSION} 安裝完成！"
    else
        fail "OpenClaw 安裝失敗"
        fail "請嘗試手動安裝: npm install -g openclaw@latest"
        exit 1
    fi
fi

# ============================================================================
# Step 5: 設定 AI 模型
# ============================================================================
step 5 "設定 AI 模型（API Key）"

echo ""
echo -e "  OpenClaw 需要一個 AI 模型來運作。"
echo -e "  最推薦的是 ${BOLD}Anthropic Claude${NC}（比 ChatGPT 更聰明的 AI）。"
echo ""
echo -e "  ${BOLD}如何取得 API Key：${NC}"
echo -e "  1. 前往 ${CYAN}https://console.anthropic.com/${NC}"
echo -e "  2. 註冊帳號（或登入）"
echo -e "  3. 到 API Keys 頁面，點「Create Key」"
echo -e "  4. 複製產生的 key（sk-ant-api03-... 開頭）"
echo ""
echo -e "  ${YELLOW}⚠ API Key 是付費的，用多少付多少。一般個人使用每月約 \$5~20 美元。${NC}"
echo ""
echo -e "  你也可以選擇其他免費/便宜的模型（Groq、Gemini 等），"
echo -e "  稍後可以用 ${BOLD}openclaw configure --section model${NC} 來改。"
echo ""

echo -e "  請選擇要設定的模型："
echo -e "  ${BOLD}1)${NC} Anthropic Claude（推薦，需付費 API Key）"
echo -e "  ${BOLD}2)${NC} Google Gemini（有免費額度）"
echo -e "  ${BOLD}3)${NC} Groq（免費但較基本）"
echo -e "  ${BOLD}4)${NC} 我已經有 Claude CLI（用現有的 claude 指令）"
echo -e "  ${BOLD}5)${NC} 先跳過，之後再設定"
echo ""

read -rp "  輸入數字 (1-5): " MODEL_CHOICE

AUTH_CHOICE=""

case "$MODEL_CHOICE" in
    1)
        echo ""
        read -rsp "  請貼上你的 Anthropic API Key（輸入時不會顯示）: " ANTHROPIC_KEY
        echo ""
        if [[ -z "$ANTHROPIC_KEY" ]]; then
            warn "沒有輸入 Key，跳過模型設定（之後可以用 openclaw configure 補設）"
        else
            AUTH_CHOICE="--auth-choice apiKey --anthropic-api-key $ANTHROPIC_KEY"
            ok "API Key 已記錄！"
        fi
        ;;
    2)
        echo ""
        echo -e "  到 ${CYAN}https://aistudio.google.com/apikey${NC} 取得免費 API Key"
        read -rsp "  請貼上你的 Gemini API Key: " GEMINI_KEY
        echo ""
        if [[ -z "$GEMINI_KEY" ]]; then
            warn "沒有輸入 Key，跳過"
        else
            AUTH_CHOICE="--auth-choice gemini-api-key --gemini-api-key $GEMINI_KEY"
            ok "Gemini API Key 已記錄！"
        fi
        ;;
    3)
        echo ""
        echo -e "  到 ${CYAN}https://console.groq.com/keys${NC} 取得免費 API Key"
        read -rsp "  請貼上你的 Groq API Key: " GROQ_KEY
        echo ""
        if [[ -z "$GROQ_KEY" ]]; then
            warn "沒有輸入 Key，跳過"
        else
            AUTH_CHOICE="--auth-choice custom-api-key --custom-base-url https://api.groq.com/openai/v1 --custom-api-key $GROQ_KEY --custom-model-id llama-3.3-70b-versatile --custom-compatibility openai"
            ok "Groq API Key 已記錄！"
        fi
        ;;
    4)
        if command -v claude &>/dev/null; then
            AUTH_CHOICE="--auth-choice claude-cli"
            ok "偵測到 Claude CLI：$(which claude)"
        else
            warn "找不到 claude 指令。請先安裝 Claude CLI："
            info "npm install -g @anthropic-ai/claude-code"
            warn "跳過模型設定"
        fi
        ;;
    5|"")
        info "跳過模型設定（之後用 openclaw configure --section model 來設定）"
        ;;
    *)
        warn "無效選擇，跳過模型設定"
        ;;
esac

# ============================================================================
# Step 6: 初始化 + 啟動 Gateway
# ============================================================================
step 6 "初始化 OpenClaw 並啟動背景服務"

info "正在執行初始化..."

# Build onboard command — always non-interactive for predictability
ONBOARD_CMD="openclaw $PROFILE_FLAG onboard --install-daemon --mode local --skip-channels --skip-skills --skip-ui --skip-search --non-interactive --accept-risk"

# Profile mode: use a different port and explicit workspace to avoid conflicts
if [[ -n "$PROFILE" ]]; then
    TEST_PORT=19789
    ONBOARD_CMD="$ONBOARD_CMD --gateway-port $TEST_PORT --workspace $HOME/.openclaw-${PROFILE}/workspace"
    info "測試模式：Gateway 使用 port ${TEST_PORT}（避免與正式環境衝突）"
fi

if [[ -n "$AUTH_CHOICE" ]]; then
    ONBOARD_CMD="$ONBOARD_CMD $AUTH_CHOICE"
    info "使用 API Key 進行初始化..."
else
    # No auth choice — use skip so onboard doesn't prompt
    ONBOARD_CMD="$ONBOARD_CMD --auth-choice skip"
    info "初始化中（模型稍後再設定）..."
fi

echo ""
eval "$ONBOARD_CMD" 2>&1 | while IFS= read -r line; do
    echo "  $line"
done
ONBOARD_EXIT=${PIPESTATUS[0]}

if [[ "$ONBOARD_EXIT" -ne 0 ]]; then
    warn "初始化過程有些警告，這通常不影響使用"
fi

echo ""

# ---------- 啟動 Gateway（依平台） ----------
start_gateway_macos() {
    sleep 2
    if openclaw $PROFILE_FLAG gateway health &>/dev/null 2>&1; then
        ok "Gateway 背景服務已啟動（launchd）！"
    else
        info "嘗試安裝 Gateway 服務..."
        openclaw $PROFILE_FLAG gateway install --force 2>/dev/null || true
        sleep 3
        if openclaw $PROFILE_FLAG gateway health &>/dev/null 2>&1; then
            ok "Gateway 背景服務已啟動！"
        else
            warn "Gateway 可能還在啟動中，稍後可用 openclaw gateway health 確認"
        fi
    fi
}

start_gateway_systemd() {
    sleep 2
    if openclaw $PROFILE_FLAG gateway health &>/dev/null 2>&1; then
        ok "Gateway 背景服務已啟動（systemd）！"
    else
        info "嘗試安裝 Gateway 服務..."
        openclaw $PROFILE_FLAG gateway install --force 2>/dev/null || true
        # systemd user service
        systemctl --user daemon-reload 2>/dev/null || true
        systemctl --user enable openclaw-gateway 2>/dev/null || true
        systemctl --user start openclaw-gateway 2>/dev/null || true
        sleep 3
        if openclaw $PROFILE_FLAG gateway health &>/dev/null 2>&1; then
            ok "Gateway 背景服務已啟動！"
        else
            warn "Gateway 可能還在啟動中，稍後可用 openclaw gateway health 確認"
        fi
    fi
}

start_gateway_manual() {
    # WSL without systemd — teach manual start
    warn "你的 WSL 環境沒有 systemd，Gateway 需要手動啟動"
    echo ""
    echo -e "  ${BOLD}每次要使用 OpenClaw 時，先在終端執行：${NC}"
    echo -e "  ${CYAN}openclaw $PROFILE_FLAG gateway &${NC}"
    echo ""
    echo -e "  ${BOLD}或者啟用 WSL2 的 systemd 支援（推薦）：${NC}"
    echo -e "  ${CYAN}echo -e '[boot]\\nsystemd=true' | sudo tee /etc/wsl.conf${NC}"
    echo -e "  然後在 PowerShell 執行 ${CYAN}wsl --shutdown${NC} 再重開 WSL"
    echo ""

    # Try starting manually for now
    info "嘗試在背景啟動 Gateway..."
    nohup openclaw $PROFILE_FLAG gateway >/dev/null 2>&1 &
    sleep 3
    if openclaw $PROFILE_FLAG gateway health &>/dev/null 2>&1; then
        ok "Gateway 已在背景啟動（PID: $!）"
        info "注意：關掉終端後 Gateway 會停止，建議啟用 systemd"
    else
        warn "Gateway 啟動失敗，請手動執行 openclaw gateway"
    fi
}

case "$DAEMON_TYPE" in
    launchd) start_gateway_macos ;;
    systemd) start_gateway_systemd ;;
    none)    start_gateway_manual ;;
esac

# ============================================================================
# Step 7: 驗證
# ============================================================================
step 7 "驗證安裝結果"

echo ""
PASS=0
TOTAL=0

# Check openclaw binary
TOTAL=$((TOTAL+1))
if command -v openclaw &>/dev/null; then
    ok "OpenClaw 指令可用"
    PASS=$((PASS+1))
else
    fail "openclaw 指令找不到"
fi

# Check config exists
TOTAL=$((TOTAL+1))
if [[ -n "$PROFILE" ]]; then
    CONFIG_DIR="$HOME/.openclaw-${PROFILE}"
else
    CONFIG_DIR="$HOME/.openclaw"
fi

if [[ -f "$CONFIG_DIR/openclaw.json" ]]; then
    ok "設定檔存在 ($CONFIG_DIR/openclaw.json)"
    PASS=$((PASS+1))
else
    fail "設定檔不存在"
fi

# Check workspace
TOTAL=$((TOTAL+1))
if [[ -d "$CONFIG_DIR/workspace" ]]; then
    ok "工作空間已建立 ($CONFIG_DIR/workspace/)"
    PASS=$((PASS+1))
else
    fail "工作空間不存在"
fi

# Check gateway
TOTAL=$((TOTAL+1))
if openclaw $PROFILE_FLAG gateway health &>/dev/null 2>&1; then
    ok "Gateway 正常運行中"
    PASS=$((PASS+1))
else
    case "$DAEMON_TYPE" in
        launchd)
            if [[ -n "$PROFILE" ]]; then
                SVCNAME="ai.openclaw-${PROFILE}.gateway"
            else
                SVCNAME="ai.openclaw.gateway"
            fi
            if launchctl list "$SVCNAME" &>/dev/null 2>&1; then
                warn "Gateway 服務已註冊但可能還在啟動中"
            else
                warn "Gateway 服務未註冊（可執行 openclaw gateway install）"
            fi
            ;;
        systemd)
            warn "Gateway 未在運行（可執行 systemctl --user start openclaw-gateway）"
            ;;
        none)
            warn "WSL 無 systemd，請手動啟動 Gateway"
            ;;
    esac
fi

echo ""
echo -e "  ──────────────────────────────────"
if [[ "$PASS" -eq "$TOTAL" ]]; then
    echo -e "  ${GREEN}${BOLD}🦞 安裝完成！全部 ${PASS}/${TOTAL} 項檢查通過${NC}"
else
    echo -e "  ${YELLOW}${BOLD}🦞 安裝大致完成（${PASS}/${TOTAL} 項通過）${NC}"
fi
echo -e "  ──────────────────────────────────"

# ---------- 接下來怎麼做 ----------
echo ""
echo -e "  ${BOLD}接下來你可以：${NC}"
echo ""

AGENT_CMD="openclaw"
if [[ -n "$PROFILE" ]]; then
    AGENT_CMD="openclaw --profile $PROFILE"
fi

echo -e "  ${BOLD}1. 跟 AI 對話（測試）${NC}"
echo -e "     ${CYAN}${AGENT_CMD} agent -m \"你好，自我介紹一下\"${NC}"
echo ""
echo -e "  ${BOLD}2. 連接 Discord / LINE / Telegram${NC}"
echo -e "     ${CYAN}${AGENT_CMD} configure --section channels${NC}"
echo ""
echo -e "  ${BOLD}3. 更改 AI 模型${NC}"
echo -e "     ${CYAN}${AGENT_CMD} configure --section model${NC}"
echo ""
echo -e "  ${BOLD}4. 健康檢查${NC}"
echo -e "     ${CYAN}${AGENT_CMD} doctor${NC}"
echo ""
echo -e "  ${BOLD}5. 查看所有指令${NC}"
echo -e "     ${CYAN}${AGENT_CMD} --help${NC}"
echo ""

if [[ -n "$PROFILE" ]]; then
    echo -e "  ${YELLOW}${BOLD}⚠ 測試模式提醒：${NC}"
    echo -e "  ${YELLOW}  所有資料都在 ~/.openclaw-${PROFILE}/${NC}"
    echo -e "  ${YELLOW}  測完要清除：${NC}"
    case "$PLATFORM" in
        macos)
            echo -e "  ${YELLOW}  rm -rf ~/.openclaw-${PROFILE} ~/Library/LaunchAgents/ai.openclaw-${PROFILE}.*${NC}"
            ;;
        *)
            echo -e "  ${YELLOW}  rm -rf ~/.openclaw-${PROFILE}${NC}"
            echo -e "  ${YELLOW}  systemctl --user stop openclaw-gateway 2>/dev/null${NC}"
            ;;
    esac
    echo ""
fi

echo -e "  ${BOLD}完整文件：${NC} ${CYAN}https://docs.openclaw.ai${NC}"
echo ""
echo -e "  ${GREEN}${BOLD}祝你用得開心！🦞${NC}"
echo ""
