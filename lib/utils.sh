#!/bin/bash
# =============================================================================
# utils.sh — 公共工具函数库
# 提供日志、彩色输出、权限检查、依赖检查等基础功能
# =============================================================================

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# 获取脚本所在目录（兼容软链接）
get_script_dir() {
    local source="${BASH_SOURCE[0]}"
    while [ -h "$source" ]; do
        local dir
        dir="$(cd -P "$(dirname "$source")" && pwd)"
        source="$(readlink "$source")"
        [[ "$source" != /* ]] && source="$dir/$source"
    done
    cd -P "$(dirname "$source")" && pwd
}

# 加载配置文件
load_config() {
    local config_file="$1"
    if [[ -f "$config_file" ]]; then
        # shellcheck source=/dev/null
        source "$config_file"
    else
        log_error "配置文件不存在: $config_file"
        return 1
    fi
}

# ---- 日志函数 ----

log_info() {
    local msg="$1"
    local timestamp
    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"
    echo -e "${GREEN}[INFO]${NC}  ${timestamp}  ${msg}"
    [[ -n "$LOG_FILE" ]] && echo "[INFO]  ${timestamp}  ${msg}" >> "$LOG_FILE" 2>/dev/null
}

log_warn() {
    local msg="$1"
    local timestamp
    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"
    echo -e "${YELLOW}[WARN]${NC}  ${timestamp}  ${msg}"
    [[ -n "$LOG_FILE" ]] && echo "[WARN]  ${timestamp}  ${msg}" >> "$LOG_FILE" 2>/dev/null
}

log_error() {
    local msg="$1"
    local timestamp
    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"
    echo -e "${RED}[ERROR]${NC} ${timestamp}  ${msg}" >&2
    [[ -n "$LOG_FILE" ]] && echo "[ERROR] ${timestamp}  ${msg}" >> "$LOG_FILE" 2>/dev/null
}

log_success() {
    local msg="$1"
    local timestamp
    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"
    echo -e "${GREEN}${BOLD}[OK]${NC}    ${timestamp}  ${msg}"
    [[ -n "$LOG_FILE" ]] && echo "[OK]    ${timestamp}  ${msg}" >> "$LOG_FILE" 2>/dev/null
}

log_step() {
    local msg="$1"
    echo -e "${CYAN}${BOLD}>>>${NC} ${msg}"
}

# ---- 分隔线 ----

print_separator() {
    echo -e "${BLUE}════════════════════════════════════════════════════════════${NC}"
}

print_banner() {
    print_separator
    echo -e "${CYAN}${BOLD}  Auto Service Installer — openEuler 24.03 LTS SP3${NC}"
    print_separator
}

# ---- 权限检查 ----

check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "此脚本需要 root 权限运行，请使用 sudo 或以 root 用户执行。"
        exit 1
    fi
}

# ---- 依赖检查 ----

check_dependency() {
    local cmd="$1"
    if ! command -v "$cmd" &>/dev/null; then
        return 1
    fi
    return 0
}

check_all_dependencies() {
    local missing=()
    local deps=("tar" "file" "rpm" "systemctl" "mkdir" "cp" "chmod" "chown" "useradd" "groupadd")

    for dep in "${deps[@]}"; do
        if ! check_dependency "$dep"; then
            missing+=("$dep")
        fi
    done

    # unzip 是可选的，但如果缺失给出警告
    if ! check_dependency "unzip"; then
        log_warn "未找到 unzip 命令，将无法处理 .zip 格式的压缩包"
        log_warn "可通过 'dnf install unzip' 安装"
    fi

    if [[ ${#missing[@]} -gt 0 ]]; then
        log_error "缺少以下必要命令: ${missing[*]}"
        log_error "请先安装缺失的依赖后重试"
        return 1
    fi

    log_info "依赖检查通过"
    return 0
}

# ---- 用户/组管理 ----

ensure_user_exists() {
    local username="$1"
    if ! id "$username" &>/dev/null; then
        log_info "创建系统用户: $username"
        useradd -r -s /sbin/nologin -M "$username" 2>/dev/null
        if [[ $? -eq 0 ]]; then
            log_success "用户 $username 创建成功"
        else
            log_warn "用户 $username 创建失败（可能已存在）"
        fi
    else
        log_info "用户 $username 已存在"
    fi
}

# ---- 确认提示 ----

confirm_action() {
    local prompt="$1"
    local response
    echo -en "${YELLOW}${prompt} [y/N]: ${NC}"
    read -r response
    case "$response" in
        [yY][eE][sS]|[yY]) return 0 ;;
        *) return 1 ;;
    esac
}

# ---- 临时目录管理 ----

create_temp_dir() {
    local temp_dir="${TEMP_DIR:-/tmp/auto-service-installer}"
    mkdir -p "$temp_dir"
    echo "$temp_dir"
}

cleanup_temp_dir() {
    local temp_dir="${TEMP_DIR:-/tmp/auto-service-installer}"
    if [[ -d "$temp_dir" ]]; then
        rm -rf "$temp_dir"
        log_info "已清理临时目录: $temp_dir"
    fi
}
