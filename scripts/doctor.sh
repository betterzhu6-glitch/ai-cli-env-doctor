#!/usr/bin/env bash
# ==============================================================================
# AI CLI Environment Doctor (v1.1.0)
# 适用平台 : macOS / Linux / WSL2
# 支持工具 : OpenAI Codex CLI | Anthropic Claude Code | Google Gemini CLI
# 使用方式 : ./scripts/doctor.sh [--target all|codex|claude|gemini] [--redact] [--no-pause]
# ==============================================================================

set -uo pipefail

TARGET="all"
REDACT=false
NO_PAUSE=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target|-t)
      TARGET="${2:-}"
      shift 2
      ;;
    --target=*)
      TARGET="${1#*=}"
      shift
      ;;
    --redact|-r)
      REDACT=true
      shift
      ;;
    --no-pause|-n)
      NO_PAUSE=true
      shift
      ;;
    --help|-h)
      echo "用法: $0 [--target all|codex|claude|gemini] [--redact] [--no-pause]"
      echo "  --target,   -t   指定检测对象：all（默认全检）| codex | claude | gemini"
      echo "  --redact,   -r   脱敏模式（隐藏真实 IP 与代理凭据，适合截图/录屏/提 Issue）"
      echo "  --no-pause, -n   运行结束后直接退出，不保持界面（适合自动化脚本/CI）"
      exit 0
      ;;
    *)
      echo "未知参数: $1" >&2
      echo "用法: $0 [--target all|codex|claude|gemini] [--redact] [--no-pause]" >&2
      exit 1
      ;;
  esac
done

TARGET="$(printf '%s' "$TARGET" | tr '[:upper:]' '[:lower:]')"
case "$TARGET" in
  all|codex|claude|gemini) ;;
  *)
    echo "错误：--target 仅支持 all / codex / claude / gemini" >&2
    exit 1
    ;;
esac

CHECK_CODEX=false; CHECK_CLAUDE=false; CHECK_GEMINI=false
[[ "$TARGET" == "all" || "$TARGET" == "codex" ]] && CHECK_CODEX=true
[[ "$TARGET" == "all" || "$TARGET" == "claude" ]] && CHECK_CLAUDE=true
[[ "$TARGET" == "all" || "$TARGET" == "gemini" ]] && CHECK_GEMINI=true

PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0
FIX_HINTS=()

UTM_BASE="utm_source=github&utm_medium=script_menu&utm_campaign=ai-cli-env-doctor"
REPO_URL="https://github.com/betterzhu6-glitch/ai-cli-env-doctor"
CODEX_GUIDE_URL="https://github.com/betterzhu6-glitch/codex-login-troubleshooter"
WELFARE_HOME_URL="https://gptwelfare.com/?${UTM_BASE}&utm_content=menu-welfare-home"
CODEX_SMS_URL="https://goodshopit.online/products/codex-phone-once-channel-2?${UTM_BASE}&utm_content=menu-codex-sms"
GPT_PLUS_URL="https://goodshopit.online/products/goodshop-gpt-plus-direct?${UTM_BASE}&utm_content=menu-gpt-plus"
GEMINI_JP_URL="https://goodshopit.online/products/google-ai-jp?${UTM_BASE}&utm_content=menu-gemini-jp"
GOOGLE_SMS_URL="https://goodshopit.online/products/goodshop-google-sms-once?${UTM_BASE}&utm_content=menu-google-sms"
CLAUDE_CAT_URL="https://goodshopit.online/categories/claude-recharge?${UTM_BASE}&utm_content=menu-claude-cat"

if [[ -t 1 ]] && [[ -z "${NO_COLOR:-}" ]]; then
  C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'
  C_RED=$'\033[0;31m'; C_GREEN=$'\033[0;32m'; C_YELLOW=$'\033[0;33m'; C_CYAN=$'\033[0;36m'
else
  C_RESET='' C_BOLD='' C_DIM='' C_RED='' C_GREEN='' C_YELLOW='' C_CYAN=''
fi

add_fix_hint() {
  local hint="$1" existing
  for existing in "${FIX_HINTS[@]+"${FIX_HINTS[@]}"}"; do
    [[ "$existing" == "$hint" ]] && return
  done
  FIX_HINTS+=("$hint")
}

section() {
  printf '\n%s%s[%s] %s%s\n' "$C_CYAN" "$C_BOLD" "$1" "$2" "$C_RESET"
  printf '%s----------------------------------------------------------------------%s\n' "$C_DIM" "$C_RESET"
}

ok()   { PASS_COUNT=$((PASS_COUNT + 1)); printf '  %s[通过]%s %s\n' "$C_GREEN" "$C_RESET" "$1"; }
warn() { WARN_COUNT=$((WARN_COUNT + 1)); printf '  %s[警告]%s %s\n' "$C_YELLOW" "$C_RESET" "$1"; }
fail() { FAIL_COUNT=$((FAIL_COUNT + 1)); printf '  %s[失败]%s %s\n' "$C_RED" "$C_RESET" "$1"; }
info() { printf '  %s[信息]%s %s\n' "$C_DIM" "$C_RESET" "$1"; }

mask_ip() {
  local ip="${1:-}"
  if [[ -z "$ip" || "$ip" == "unknown" ]]; then echo "未知"; return; fi
  if [[ "$REDACT" == true ]]; then
    if [[ "$ip" == *:* ]]; then echo "${ip%%:*}:****:****"
    elif [[ "$ip" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then echo "$ip" | awk -F. '{printf "%s.%s.*.*\n", $1, $2}'
    else echo "$ip"; fi
  else
    echo "$ip"
  fi
}

mask_secret() {
  local s="${1:-}" len="${#1}"
  if (( len >= 10 )); then echo "${s:0:7}****... (长度=${len})"
  else echo "**** (长度=${len})"; fi
}

sanitize_proxy_url() { printf '%s' "${1:-}" | sed -E 's#(://)[^/@]+@#\1***@#'; }

json_field() {
  printf '%s' "$1" | grep -oE "\"$2\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" 2>/dev/null \
    | head -n 1 | sed -E "s/\"$2\"[[:space:]]*:[[:space:]]*\"([^\"]*)\"/\1/" || true
}

parse_http_date_epoch() {
  local date_str="$1" epoch=""
  if command -v python3 >/dev/null 2>&1; then
    epoch="$(python3 -c "import email.utils, sys; print(int(email.utils.parsedate_to_datetime(sys.argv[1]).timestamp()))" "$date_str" 2>/dev/null || true)"
  fi
  [[ -z "$epoch" ]] && epoch="$(date -u -d "$date_str" +%s 2>/dev/null || true)"
  [[ -z "$epoch" ]] && epoch="$(LC_ALL=C date -j -u -f '%a, %d %b %Y %H:%M:%S GMT' "$date_str" +%s 2>/dev/null || true)"
  printf '%s' "$epoch"
}

if ! command -v curl >/dev/null 2>&1; then
  echo "错误：未检测到 curl，请先安装 curl 后重试。" >&2
  exit 1
fi

REDACT_LABEL="标准模式"
[[ "$REDACT" == true ]] && REDACT_LABEL="已开启（脱敏）"
printf '%s%s' "$C_CYAN" "$C_BOLD"
echo "======================================================================"
echo "     AI CLI Environment Doctor (v1.1.0 · Codex / Claude / Gemini)"
echo "======================================================================"
printf '%s' "$C_RESET"
printf '%s系统: %s | 检测范围: %s | UTC: %s | 模式: %s%s\n\n' \
  "$C_DIM" "$(uname -s) $(uname -m)" "$TARGET" "$(date -u '+%Y-%m-%d %H:%M:%S')" "$REDACT_LABEL" "$C_RESET"
printf '%s%s[体检说明]%s\n' "$C_CYAN" "$C_BOLD" "$C_RESET"
echo "  一站式诊断三大 AI 编程终端（Codex CLI / Claude Code / Gemini CLI）的运行环境、"
echo "  代理继承、环境变量冲突、出口风控、端到端连通性与时钟同步，定位 403/超时/登录失败根因。"
printf '%s  判读：[通过] 正常基线 | [警告] 存在冲突或风控隐患 | [失败] 阻断项需先修复%s\n' "$C_DIM" "$C_RESET"

# [1/7] Runtime & CLIs
section "1/7" "Node.js 运行时与 CLI 安装状态"
if command -v node >/dev/null 2>&1; then
  NODE_VER="$(node -v 2>/dev/null || echo 'unknown')"
  NODE_MAJOR="$(printf '%s' "$NODE_VER" | sed -E 's/^v([0-9]+).*/\1/')"
  if [[ "$NODE_MAJOR" =~ ^[0-9]+$ ]]; then
    if (( NODE_MAJOR >= 20 )); then
      ok "Node.js 版本满足全系列 CLI 要求: ${NODE_VER}"
    elif (( NODE_MAJOR >= 18 )); then
      warn "Node.js 版本为 ${NODE_VER}（满足 Claude/Codex，但 Gemini CLI 建议 v20+）"
      add_fix_hint "【升级 Node.js】建议通过 nvm 安装 Node.js v20 LTS：nvm install --lts && nvm use --lts"
    else
      fail "Node.js 版本过低 (${NODE_VER})，三大 AI CLI 均需 Node.js v18/v20+"
      add_fix_hint "【升级 Node.js】请通过 nvm 安装 Node.js v20+ LTS，避免使用 sudo npm install -g。"
    fi
  fi
else
  warn "未检测到 Node.js（原生安装版 Claude Code 可不依赖，但 Codex/Gemini CLI 需要 Node.js v20+）"
fi

if [[ "$CHECK_CODEX" == true ]]; then
  if command -v codex >/dev/null 2>&1; then
    ok "Codex CLI 已安装: $(command -v codex) ($(codex --version 2>/dev/null | head -n 1 || echo '未知版本'))"
  else
    info "Codex CLI 未安装（安装: npm i -g @openai/codex 或 brew install --cask codex）"
  fi
fi
if [[ "$CHECK_CLAUDE" == true ]]; then
  if command -v claude >/dev/null 2>&1; then
    ok "Claude Code CLI 已安装: $(command -v claude) ($(claude --version 2>/dev/null | head -n 1 || echo '未知版本'))"
  else
    info "Claude Code 未安装（官方原生安装: curl -fsSL https://claude.ai/install.sh | bash）"
  fi
fi
if [[ "$CHECK_GEMINI" == true ]]; then
  if command -v gemini >/dev/null 2>&1; then
    ok "Gemini CLI 已安装: $(command -v gemini) ($(gemini --version 2>/dev/null | head -n 1 || echo '未知版本'))"
  else
    info "Gemini CLI 未安装（安装: npm i -g @google/gemini-cli）"
  fi
fi

# [2/7] Proxy
section "2/7" "代理配置与终端继承检测"
PROXY_ACTIVE=false
for var in HTTP_PROXY HTTPS_PROXY ALL_PROXY http_proxy https_proxy all_proxy; do
  val="${!var:-}"
  if [[ -n "$val" ]]; then
    PROXY_ACTIVE=true
    info "终端环境变量 ${var}=$(sanitize_proxy_url "$val")"
  fi
done
if [[ "$PROXY_ACTIVE" == true ]]; then
  NO_PROXY_VAL="${NO_PROXY:-${no_proxy:-}}"
  if [[ "$NO_PROXY_VAL" == *"localhost"* && "$NO_PROXY_VAL" == *"127.0.0.1"* ]]; then
    ok "NO_PROXY 已放行本机回环地址（防止 OAuth 本地回调超时）"
  else
    warn "已配置终端代理，但 NO_PROXY 未放行 localhost / 127.0.0.1"
    add_fix_hint "【放行本地回调】执行：export NO_PROXY=\"localhost,127.0.0.1,::1\""
  fi
else
  info "未检测到终端代理环境变量（依赖系统 TUN 模式或直连网络）"
fi

# [3/7] Env conflicts & port 1455
section "3/7" "环境变量冲突、端口占用与本地凭证检查"
if [[ "$CHECK_CODEX" == true ]]; then
  if [[ -n "${OPENAI_API_KEY:-}" && -f "$HOME/.codex/auth.json" ]]; then
    warn "Codex 冲突预警：同时存在 OPENAI_API_KEY ($(mask_secret "$OPENAI_API_KEY")) 与 ~/.codex/auth.json，订阅账号易报 insufficient_quota"
    add_fix_hint "【解决 Codex 计费冲突】若使用 ChatGPT Plus/Pro 订阅登录，执行：unset OPENAI_API_KEY"
  elif [[ -n "${OPENAI_API_KEY:-}" ]]; then
    info "Codex API Key 模式已配置: OPENAI_API_KEY=$(mask_secret "$OPENAI_API_KEY")"
  elif [[ -f "$HOME/.codex/auth.json" ]]; then
    info "检测到 ~/.codex/auth.json（OAuth 登录态缓存）"
  else
    ok "Codex 本地凭证目录干净，无环境变量冲突"
  fi
  [[ -n "${OPENAI_BASE_URL:-}" ]] && info "OPENAI_BASE_URL=${OPENAI_BASE_URL}"
  if command -v lsof >/dev/null 2>&1 && lsof -iTCP:1455 -sTCP:LISTEN -t >/dev/null 2>&1; then
    PIDS="$(lsof -iTCP:1455 -sTCP:LISTEN -t 2>/dev/null | tr '\n' ',' | sed 's/,$//')"
    warn "本地 OAuth 回调端口 1455 已被占用（PID: ${PIDS}）"
    add_fix_hint "【释放 1455 端口】kill ${PIDS}，或改用设备码登录：codex login --device-auth"
  else
    ok "Codex 回调端口 localhost:1455 未见占用"
  fi
fi

if [[ "$CHECK_CLAUDE" == true ]]; then
  if [[ -n "${ANTHROPIC_API_KEY:-}" ]]; then
    warn "检测到 ANTHROPIC_API_KEY=$(mask_secret "$ANTHROPIC_API_KEY")（使用 Pro/Max 账号登录时残留 Key 会覆盖订阅态）"
    add_fix_hint "【排查 Claude Key 冲突】使用官方 Pro/Max 订阅时请执行：unset ANTHROPIC_API_KEY；若用中转 API 网关则可忽略。"
  else
    ok "Claude Code 未检测到冲突的 ANTHROPIC_API_KEY 残留"
  fi
  [[ -n "${ANTHROPIC_AUTH_TOKEN:-}" ]] && info "ANTHROPIC_AUTH_TOKEN=$(mask_secret "$ANTHROPIC_AUTH_TOKEN")"
  [[ -n "${ANTHROPIC_BASE_URL:-}" ]] && info "Claude 自定义网关 ANTHROPIC_BASE_URL=${ANTHROPIC_BASE_URL}"
fi

if [[ "$CHECK_GEMINI" == true ]]; then
  if [[ -n "${GEMINI_API_KEY:-}" ]]; then
    info "已配置 GEMINI_API_KEY=$(mask_secret "$GEMINI_API_KEY")"
  else
    info "未配置 GEMINI_API_KEY（将使用 Google 账号 OAuth 交互登录）"
  fi
  if [[ -n "${GOOGLE_CLOUD_PROJECT:-}" ]]; then
    info "GOOGLE_CLOUD_PROJECT=${GOOGLE_CLOUD_PROJECT}"
  else
    info "未配置 GOOGLE_CLOUD_PROJECT（Workspace / Code Assist 报 missing project 时需设置）"
  fi
fi

# [4/7] Outbound IPv4 & ASN
section "4/7" "出口 IPv4、归属地与 ASN 风控评估"
OUT_IP=""
IPINFO_JSON="$(curl -4 -s --max-time 10 https://ipinfo.io/json 2>/dev/null || true)"
if [[ -z "$IPINFO_JSON" ]]; then
  fail "无法访问 ipinfo.io 获取出口 IP（请检查终端代理或开启 TUN 模式）"
  add_fix_hint "【修复终端出网】确认代理在线并开启 TUN 模式，或导出 HTTPS_PROXY=http://127.0.0.1:7890 后重试。"
else
  OUT_IP="$(json_field "$IPINFO_JSON" "ip")"
  OUT_COUNTRY="$(json_field "$IPINFO_JSON" "country")"
  OUT_REGION="$(json_field "$IPINFO_JSON" "region")"
  OUT_ORG="$(json_field "$IPINFO_JSON" "org")"
  info "出口 IP  : $(mask_ip "$OUT_IP")"
  info "归属地区 : ${OUT_COUNTRY:-未知} (${OUT_REGION:-未知})"
  info "运营商   : ${OUT_ORG:-未知}"
  case "${OUT_COUNTRY:-}" in
    CN|HK|MO|RU|BY|IR|KP|SY|CU)
      fail "当前地区 '${OUT_COUNTRY}' 属于 OpenAI / Anthropic / Google AI 受限区，极易秒报 403"
      add_fix_hint "【切换受支持地区】当前出口地区为 ${OUT_COUNTRY}，请切换至美国 (US)、日本 (JP)、新加坡 (SG) 或英国 (UK) 节点。"
      ;;
    "") warn "未能识别出口国家代码" ;;
    *) ok "出口地区 '${OUT_COUNTRY}' 位于主流 AI 服务支持区" ;;
  esac
  if echo "${OUT_ORG:-}" | grep -iqE 'amazon|aws|google|digitalocean|vultr|linode|akamai|ovh|hetzner|oracle|alibaba|tencent|microsoft|azure|choopa|m247|datacamp'; then
    warn "检测到数据中心/云厂商机房 ASN (${OUT_ORG})，易触发 Claude 403 / Codex 强制手机验证"
    add_fix_hint "【降低 IP 风控】机房共享 IP 易触发风控拦截，建议切换纯净住宅/原生 ISP 节点。"
  else
    ok "运营商 ASN 未命中常见高危共享机房特征"
  fi
fi

# [5/7] IPv6
section "5/7" "IPv6 双栈泄漏检测"
IPV6_OUT="$(curl -6 -s --max-time 3 https://api64.ipify.org 2>/dev/null | tr -d '\r\n' || true)"
if [[ -n "$IPV6_OUT" && "$IPV6_OUT" == *:* ]]; then
  warn "检测到直连 IPv6 出口流量活跃: $(mask_ip "$IPV6_OUT")"
  add_fix_hint "【关闭 IPv6 泄漏】在系统网络设置或代理软件中禁用 IPv6 直连分流。"
else
  ok "未检测到本机 IPv6 双栈泄漏"
fi

# [6/7] Endpoints
section "6/7" "AI 服务端点连通性与 WAF / 路由检测"
if [[ "$CHECK_CODEX" == true ]]; then
  CF_TRACE="$(curl -s --max-time 10 https://chatgpt.com/cdn-cgi/trace 2>/dev/null | tr -d '\r' || true)"
  if [[ -n "$CF_TRACE" ]]; then
    CF_IP="$(printf '%s\n' "$CF_TRACE" | grep '^ip=' | head -n 1 | cut -d= -f2 || true)"
    CF_LOC="$(printf '%s\n' "$CF_TRACE" | grep '^loc=' | head -n 1 | cut -d= -f2 || true)"
    CF_COLO="$(printf '%s\n' "$CF_TRACE" | grep '^colo=' | head -n 1 | cut -d= -f2 || true)"
    ok "OpenAI/ChatGPT 边缘连通正常（机房=${CF_COLO:-?}，识别地区=${CF_LOC:-?}，出口=$(mask_ip "${CF_IP:-unknown}")）"
    if [[ -n "$OUT_IP" && -n "$CF_IP" && "$OUT_IP" != "$CF_IP" ]]; then
      warn "检测到 OpenAI 路由分流（ipinfo 出口 IP 与 chatgpt.com 边缘 IP 不一致）"
      add_fix_hint "【统一 OpenAI 路由】将 openai.com / chatgpt.com / auth.openai.com 锁定到同一节点，并关闭代理出口 IPv6。"
    fi
  else
    fail "无法连通 chatgpt.com 边缘网关"
  fi
  OA_CODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 https://auth.openai.com/ 2>/dev/null || true)"
  OA_CODE="${OA_CODE:-000}"
  if [[ "$OA_CODE" =~ ^(200|301|302|307|308|404)$ ]]; then
    ok "Codex 鉴权端点 auth.openai.com 连通正常（HTTP ${OA_CODE}）"
  elif [[ "$OA_CODE" == "403" ]]; then
    warn "Codex 鉴权端点 auth.openai.com 返回 HTTP 403（IP 触发 WAF 拦截）"
    add_fix_hint "【解决 Codex 403】更换纯净节点重试，或使用 printenv OPENAI_API_KEY | codex login --with-api-key。"
  else
    fail "Codex 鉴权端点 auth.openai.com 不可达（HTTP ${OA_CODE}）"
  fi
fi

if [[ "$CHECK_CLAUDE" == true ]]; then
  CL_CODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 https://api.anthropic.com/ 2>/dev/null || true)"
  CL_CODE="${CL_CODE:-000}"
  if [[ "$CL_CODE" =~ ^(200|301|302|401|404|405)$ ]]; then
    ok "Claude API 端点 api.anthropic.com 连通正常（HTTP ${CL_CODE}）"
  elif [[ "$CL_CODE" == "403" ]]; then
    warn "Claude API 端点 api.anthropic.com 返回 HTTP 403（地区或 IP 被风控拒绝）"
    add_fix_hint "【解决 Claude Code 403】切换美/日/英纯净节点，或使用 ANTHROPIC_BASE_URL + ANTHROPIC_AUTH_TOKEN 接入兼容 API 网关。"
  else
    fail "Claude API 端点 api.anthropic.com 不可达（HTTP ${CL_CODE}）"
  fi
  CL_TRACE="$(curl -s --max-time 10 https://claude.ai/cdn-cgi/trace 2>/dev/null | tr -d '\r' || true)"
  if [[ -n "$CL_TRACE" ]]; then
    CL_LOC="$(printf '%s\n' "$CL_TRACE" | grep '^loc=' | head -n 1 | cut -d= -f2 || true)"
    CL_COLO="$(printf '%s\n' "$CL_TRACE" | grep '^colo=' | head -n 1 | cut -d= -f2 || true)"
    ok "Claude 网页登录边缘 claude.ai 连通正常（机房=${CL_COLO:-?}，识别地区=${CL_LOC:-?}）"
  else
    warn "claude.ai 边缘探测失败或超时（可能导致 claude /login 授权卡住）"
  fi
fi

if [[ "$CHECK_GEMINI" == true ]]; then
  GM_CODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 https://generativelanguage.googleapis.com/ 2>/dev/null || true)"
  GM_CODE="${GM_CODE:-000}"
  if [[ "$GM_CODE" =~ ^(200|301|302|400|401|404)$ ]]; then
    ok "Gemini API 端点 generativelanguage.googleapis.com 连通正常（HTTP ${GM_CODE}）"
  elif [[ "$GM_CODE" == "403" ]]; then
    warn "Gemini API 端点返回 HTTP 403（端点可达，请确认地区支持或 GOOGLE_CLOUD_PROJECT 配置）"
  else
    fail "Gemini API 端点不可达（HTTP ${GM_CODE}，会导致 Gemini CLI 报 AggregateError [ETIMEDOUT]）"
    add_fix_hint "【解决 Gemini CLI ETIMEDOUT】开启代理 TUN 模式或导出 HTTPS_PROXY 后运行 gemini -d 排查。"
  fi
fi

# [7/7] Clock skew
section "7/7" "系统时钟偏移检测（NTP / OAuth 校验）"
SERVER_DATE="$(curl -sI --max-time 8 https://api.openai.com 2>/dev/null | grep -i '^date:' | head -n 1 | sed -E 's/^[Dd]ate:[[:space:]]*//' | tr -d '\r' || true)"
if [[ -z "$SERVER_DATE" ]]; then
  warn "未能获取到远端 HTTP Date 时间头，请手动确认系统时钟准确"
else
  LOCAL_EPOCH="$(date -u +%s)"
  REMOTE_EPOCH="$(parse_http_date_epoch "$SERVER_DATE")"
  if [[ -n "$REMOTE_EPOCH" && "$REMOTE_EPOCH" =~ ^[0-9]+$ ]]; then
    DIFF=$(( LOCAL_EPOCH - REMOTE_EPOCH ))
    ABS_DIFF=${DIFF#-}
    if (( ABS_DIFF <= 30 )); then
      ok "系统时钟与服务端同步正常（误差: ${ABS_DIFF} 秒）"
    else
      fail "系统时钟偏差达 ${ABS_DIFF} 秒（>30 秒），OAuth / JWT 登录校验将失败！"
      add_fix_hint "【校准系统时间】开启系统自动时间同步（NTP），保证与 UTC 误差 <= 30 秒。"
    fi
  else
    info "远端 UTC 时间: ${SERVER_DATE}"
  fi
fi

# Summary
printf '\n%s%s======================================================================%s\n' "$C_CYAN" "$C_BOLD" "$C_RESET"
printf '%s体检汇总：%s%s%d 通过%s | %s%d 警告%s | %s%d 失败%s\n' \
  "$C_BOLD" "$C_RESET" "$C_GREEN" "$PASS_COUNT" "$C_RESET" "$C_YELLOW" "$WARN_COUNT" "$C_RESET" "$C_RED" "$FAIL_COUNT" "$C_RESET"
printf '%s%s======================================================================%s\n' "$C_CYAN" "$C_BOLD" "$C_RESET"

EXIT_CODE=0
if (( FAIL_COUNT > 0 )); then
  printf '%s[结论]%s 存在阻断项，请优先修复上方 [失败] 项再重新登录对应 AI CLI。\n' "$C_RED" "$C_RESET"
  EXIT_CODE=2
elif (( WARN_COUNT > 0 )); then
  printf '%s[结论]%s 基础连通可用，但存在 [警告] 项（可能引发 403、代理分流或登录掉线），建议按下方指引优化。\n' "$C_YELLOW" "$C_RESET"
else
  printf '%s[结论]%s 当前环境达到低风控稳定基线，可顺畅运行 Codex / Claude Code / Gemini CLI！\n' "$C_GREEN" "$C_RESET"
fi

if (( ${#FIX_HINTS[@]} > 0 )); then
  printf '\n%s%s[针对性修复方案]%s\n' "$C_YELLOW" "$C_BOLD" "$C_RESET"
  IDX=1
  for hint in "${FIX_HINTS[@]}"; do
    printf '  %d. %s\n' "$IDX" "$hint"
    IDX=$((IDX + 1))
  done
fi

printf '\n%s项目主页: %s%s\n' "$C_DIM" "$REPO_URL" "$C_RESET"
printf '%sCodex 深度排错: %s%s\n' "$C_DIM" "$CODEX_GUIDE_URL" "$C_RESET"

open_browser_url() {
  local url="$1" label="$2"
  if command -v open >/dev/null 2>&1; then
    open "$url" >/dev/null 2>&1 && printf '  %s-> 已在默认浏览器打开 %s: %s%s\n' "$C_GREEN" "$label" "$url" "$C_RESET" && return
  elif command -v wslview >/dev/null 2>&1; then
    wslview "$url" >/dev/null 2>&1 && printf '  %s-> 已在默认浏览器打开 %s: %s%s\n' "$C_GREEN" "$label" "$url" "$C_RESET" && return
  elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$url" >/dev/null 2>&1 &
    printf '  %s-> 已在默认浏览器打开 %s: %s%s\n' "$C_GREEN" "$label" "$url" "$C_RESET"
    return
  elif command -v cmd.exe >/dev/null 2>&1; then
    local cmd_url="${url//&/^&}"
    cmd.exe /c start "" "$cmd_url" >/dev/null 2>&1 && printf '  %s-> 已在默认浏览器打开 %s: %s%s\n' "$C_GREEN" "$label" "$url" "$C_RESET" && return
  fi
  printf '  %s-> 未检测到图形浏览器打开命令，请手动复制访问: %s%s\n' "$C_YELLOW" "$url" "$C_RESET"
}

show_interactive_menu() {
  local is_interactive=false
  if [[ "$NO_PAUSE" != true && -t 0 && -t 1 ]]; then
    is_interactive=true
  fi

  printf '\n'
  if [[ "$REDACT" == true ]]; then
    if [[ "$is_interactive" == true ]]; then
      printf '%s当前处于脱敏模式（--redact），已自动隐藏真实 IP、代理凭据与外部扩展链接。%s\n' "$C_DIM" "$C_RESET"
      printf '%s按 Enter 键关闭退出... (自动化调用可加 --no-pause 跳过停留)%s' "$C_CYAN" "$C_RESET"
      read -r _ || true
    fi
    return
  fi

  printf '%s----------------------------------------------------------------------%s\n' "$C_DIM" "$C_RESET"
  printf '%s%s[一键快捷跳转]%s（按对应 CLI 场景输入序号在浏览器打开）\n' "$C_CYAN" "$C_BOLD" "$C_RESET"
  echo "  [1] AI 福利站：Codex / Claude / Gemini 免费图文教程 : gptwelfare.com/"
  echo "  [2] Codex 单次接码·渠道2（过 add-phone 手机验证）   : goodshopit.online/products/codex-phone-once-channel-2"
  echo "  [3] ChatGPT Plus 本人直充（含 Codex 配额·免密码）   : goodshopit.online/products/goodshop-gpt-plus-direct"
  echo "  [4] Gemini 日区本人直充（免学生证·正价现货）        : goodshopit.online/products/google-ai-jp"
  echo "  [5] Google 一次性短信接码（过 Google 手机验证）     : goodshopit.online/products/goodshop-google-sms-once"
  echo "  [6] Claude 充值专区（Pro / API 方案核对）           : goodshopit.online/categories/claude-recharge"
  echo "  [7] Codex 7 项深度登录与手机验证排查工具            : ${CODEX_GUIDE_URL}"
  if [[ "$is_interactive" == true ]]; then
    printf '%s  [Enter] 直接关闭退出%s\n' "$C_DIM" "$C_RESET"
  fi
  printf '%s----------------------------------------------------------------------%s\n' "$C_DIM" "$C_RESET"

  [[ "$is_interactive" != true ]] && return

  local choice=""
  while true; do
    printf '%s请输入 1~7 一键跳转浏览器，或直接按 Enter 退出: %s' "$C_CYAN" "$C_RESET"
    if ! read -r choice; then break; fi
    choice="$(printf '%s' "$choice" | tr -d '[:space:]')"
    case "$choice" in
      ""|0|q|Q) break ;;
      1) open_browser_url "$WELFARE_HOME_URL" "AI 福利站免费图文教程" ;;
      2) open_browser_url "$CODEX_SMS_URL" "Codex 单次接码·渠道2" ;;
      3) open_browser_url "$GPT_PLUS_URL" "ChatGPT Plus 本人直充" ;;
      4) open_browser_url "$GEMINI_JP_URL" "Gemini 日区本人直充" ;;
      5) open_browser_url "$GOOGLE_SMS_URL" "Google 一次性短信接码" ;;
      6) open_browser_url "$CLAUDE_CAT_URL" "Claude 充值专区" ;;
      7) open_browser_url "$CODEX_GUIDE_URL" "Codex 7 项深度排错工具" ;;
      *) printf '  %s输入无效，请输入 1~7，或直接按 Enter 键关闭退出。%s\n' "$C_YELLOW" "$C_RESET" ;;
    esac
  done
}

show_interactive_menu

exit "$EXIT_CODE"
