#!/bin/bash
# =============================================================================
#  Auto Service Installer — openEuler 24.03 LTS SP3
# =============================================================================
#  自动识别服务压缩包并进行解压安装的插件
#
#  用法:
#    ./"service installation.sh" [选项] <压缩包文件>
#    ./"service installation.sh" --scan <目录>
#
#  选项:
#    -h, --help        显示帮助信息
#    -s, --scan <dir>  扫描目录下所有压缩包并逐一安装
#    -d, --dry-run     预览模式，只识别不安装
#    -n, --no-enable   安装后不自动启用 systemd 服务
#    -y, --yes         跳过确认提示，自动安装
#    -v, --version     显示版本信息
# =============================================================================

VERSION="1.0.0"

# 获取脚本所在目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 加载所有模块
source "${SCRIPT_DIR}/lib/utils.sh"
source "${SCRIPT_DIR}/conf/config.conf"
source "${SCRIPT_DIR}/conf/service_rules.conf"
source "${SCRIPT_DIR}/lib/archive_detector.sh"
source "${SCRIPT_DIR}/lib/extractor.sh"
source "${SCRIPT_DIR}/lib/service_identifier.sh"
source "${SCRIPT_DIR}/lib/systemd_generator.sh"
source "${SCRIPT_DIR}/lib/installer.sh"

# ---- 全局变量 ----
DRY_RUN=false
NO_ENABLE=false
AUTO_YES=false
SCAN_MODE=false
SCAN_DIR=""
TARGET_FILE=""

# ---- 帮助信息 ----

show_help() {
    cat << 'HELP_EOF'
╔══════════════════════════════════════════════════════════════╗
║           Auto Service Installer v1.0.0                      ║
║           openEuler 24.03 LTS SP3 专用                       ║
╚══════════════════════════════════════════════════════════════╝

用法:
    ./"service installation.sh" [选项] <压缩包文件>
    ./"service installation.sh" --scan <目录>

选项:
    -h, --help        显示此帮助信息
    -s, --scan <dir>  扫描指定目录下所有压缩包并逐一安装
    -d, --dry-run     预览模式 — 只进行识别和分析，不实际安装
    -n, --no-enable   安装后不自动启用 systemd 服务
    -y, --yes         跳过交互确认，直接安装
    -v, --version     显示版本号

支持的压缩格式:
    .tar.gz / .tgz    gzip 压缩的 tar 包
    .tar.bz2 / .tbz2  bzip2 压缩的 tar 包
    .tar.xz / .txz    xz 压缩的 tar 包
    .zip              ZIP 压缩包
    .rpm              RPM 软件包

支持自动识别的服务:
    nginx             Nginx HTTP 服务器
    mysql             MySQL / MariaDB 数据库
    redis             Redis 内存数据存储
    postgresql        PostgreSQL 数据库
    opengauss         openGauss 数据库
    tomcat            Apache Tomcat 应用服务器
    elasticsearch     Elasticsearch 搜索引擎
    kafka             Apache Kafka 消息队列
    zookeeper         Apache ZooKeeper
    mongodb           MongoDB NoSQL 数据库

示例:
    # 安装单个压缩包
    sudo ./"service installation.sh" nginx-1.24.0.tar.gz

    # 预览模式（不实际安装）
    sudo ./"service installation.sh" --dry-run redis-7.2.tar.gz

    # 扫描目录下所有压缩包
    sudo ./"service installation.sh" --scan /opt/packages/

    # 跳过确认直接安装
    sudo ./"service installation.sh" -y mysql-8.0.tar.gz
HELP_EOF
}

show_version() {
    echo "Auto Service Installer v${VERSION}"
    echo "Target OS: openEuler 24.03 LTS SP3"
}

# ---- 参数解析 ----

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help)
                show_help
                exit 0
                ;;
            -v|--version)
                show_version
                exit 0
                ;;
            -d|--dry-run)
                DRY_RUN=true
                shift
                ;;
            -n|--no-enable)
                NO_ENABLE=true
                AUTO_ENABLE_SERVICE="false"
                shift
                ;;
            -y|--yes)
                AUTO_YES=true
                shift
                ;;
            -s|--scan)
                SCAN_MODE=true
                if [[ -n "$2" && "$2" != -* ]]; then
                    SCAN_DIR="$2"
                    shift 2
                else
                    log_error "--scan 选项需要指定目录路径"
                    exit 1
                fi
                ;;
            -*)
                log_error "未知选项: $1"
                echo "使用 --help 查看帮助信息"
                exit 1
                ;;
            *)
                TARGET_FILE="$1"
                shift
                ;;
        esac
    done

    # 验证参数
    if [[ "$SCAN_MODE" == "false" && -z "$TARGET_FILE" ]]; then
        log_error "请指定压缩包文件或使用 --scan 扫描目录"
        echo ""
        show_help
        exit 1
    fi
}

# ---- 处理单个压缩包 ----

process_single_file() {
    local filepath="$1"

    if [[ ! -f "$filepath" ]]; then
        log_error "文件不存在: $filepath"
        return 1
    fi

    print_banner
    log_info "处理文件: $filepath"
    echo ""

    # 第一步: 检测压缩包格式
    log_step "步骤 1/4 — 检测压缩包格式"
    local archive_type
    archive_type="$(detect_archive_type "$filepath")"

    if [[ "$archive_type" == "unknown" ]]; then
        log_error "不支持的文件格式: $filepath"
        return 1
    fi
    log_success "格式识别: $archive_type"
    echo ""

    # 第二步: 解压 (RPM 除外)
    log_step "步骤 2/4 — 解压文件"
    local extracted_dir=""
    if [[ "$archive_type" != "rpm" ]]; then
        extracted_dir="$(get_extract_dir "$filepath")"
        extract_archive "$filepath" "$extracted_dir"
        if [[ $? -ne 0 ]]; then
            log_error "解压失败"
            return 1
        fi
        # extract_archive 会输出实际的解压目录
        if [[ ! -d "$extracted_dir" ]]; then
            log_error "解压目录不存在: $extracted_dir"
            return 1
        fi
    else
        log_info "RPM 包无需预解压"
    fi
    echo ""

    # 第三步: 识别服务
    log_step "步骤 3/4 — 识别服务类型"
    local service_name
    service_name="$(identify_service "$filepath" "$extracted_dir")"

    if [[ "$service_name" == "unknown" ]]; then
        log_error "无法自动识别此压缩包中的服务"
        log_info "文件名: $(basename "$filepath")"
        if [[ -n "$extracted_dir" && -d "$extracted_dir" ]]; then
            log_info "解压目录内容:"
            ls -la "$extracted_dir" 2>/dev/null | head -20
        fi
        return 1
    fi
    echo ""

    # 显示识别结果摘要
    print_separator
    echo -e "  ${BOLD}识别结果摘要${NC}"
    print_separator
    echo -e "  文件:     $(basename "$filepath")"
    echo -e "  格式:     $archive_type"
    echo -e "  服务:     ${GREEN}${BOLD}$service_name${NC}"

    local rule
    rule="$(get_service_rule "$service_name")"
    if [[ -n "$rule" ]]; then
        echo -e "  端口:     $(get_rule_field "$rule" 5)"
        echo -e "  用户:     $(get_rule_field "$rule" 6)"
        echo -e "  描述:     $(get_rule_field "$rule" 7)"
    fi
    print_separator
    echo ""

    # Dry-run 模式到此结束
    if [[ "$DRY_RUN" == "true" ]]; then
        log_info "预览模式 — 不执行实际安装"
        return 0
    fi

    # 确认安装
    if [[ "$AUTO_YES" != "true" ]]; then
        if ! confirm_action "是否确认安装 $service_name？"; then
            log_info "用户取消安装"
            return 0
        fi
    fi
    echo ""

    # 第四步: 安装
    log_step "步骤 4/4 — 安装服务"
    install_service "$filepath" "$archive_type" "$service_name" "$extracted_dir"
    local install_result=$?

    echo ""
    if [[ $install_result -eq 0 ]]; then
        print_separator
        echo -e "  ${GREEN}${BOLD}✔ 服务 $service_name 安装完成!${NC}"
        print_separator
        echo ""
        echo "  常用命令:"
        echo "    systemctl start   ${service_name}   # 启动服务"
        echo "    systemctl stop    ${service_name}   # 停止服务"
        echo "    systemctl status  ${service_name}   # 查看状态"
        echo "    systemctl restart ${service_name}   # 重启服务"
        echo "    journalctl -u     ${service_name}   # 查看日志"
        echo ""
    else
        log_error "服务 $service_name 安装失败"
    fi

    return $install_result
}

# ---- 扫描目录模式 ----

process_scan_dir() {
    local dir="$1"

    if [[ ! -d "$dir" ]]; then
        log_error "扫描目录不存在: $dir"
        return 1
    fi

    print_banner
    log_info "扫描目录: $dir"
    echo ""

    # 收集所有支持的压缩包
    local archives=()
    while IFS= read -r file; do
        archives+=("$file")
    done < <(list_archives_in_dir "$dir")

    if [[ ${#archives[@]} -eq 0 ]]; then
        log_warn "在 $dir 中未找到支持的压缩包"
        return 1
    fi

    log_info "找到 ${#archives[@]} 个压缩包:"
    echo ""
    local i=1
    for archive in "${archives[@]}"; do
        local type
        type="$(detect_archive_type "$archive")"
        echo -e "  ${CYAN}[$i]${NC} $(basename "$archive") (${type})"
        ((i++))
    done
    echo ""

    if [[ "$DRY_RUN" != "true" && "$AUTO_YES" != "true" ]]; then
        if ! confirm_action "是否开始逐一安装以上 ${#archives[@]} 个压缩包？"; then
            log_info "用户取消安装"
            return 0
        fi
    fi

    # 逐一处理
    local success=0
    local failed=0
    for archive in "${archives[@]}"; do
        echo ""
        process_single_file "$archive"
        if [[ $? -eq 0 ]]; then
            ((success++))
        else
            ((failed++))
        fi
    done

    # 汇总
    echo ""
    print_separator
    echo -e "  ${BOLD}批量安装完成${NC}"
    echo -e "  成功: ${GREEN}$success${NC}  失败: ${RED}$failed${NC}  总计: ${#archives[@]}"
    print_separator
}

# ---- 主流程 ----

main() {
    parse_args "$@"

    # 权限检查（dry-run 模式可以不需要 root）
    if [[ "$DRY_RUN" != "true" ]]; then
        check_root
    fi

    # 依赖检查
    check_all_dependencies || exit 1

    # 初始化日志文件
    if [[ -n "$LOG_FILE" ]]; then
        local log_dir
        log_dir="$(dirname "$LOG_FILE")"
        mkdir -p "$log_dir" 2>/dev/null
        touch "$LOG_FILE" 2>/dev/null
    fi

    # 创建临时目录
    create_temp_dir > /dev/null

    if [[ "$SCAN_MODE" == "true" ]]; then
        process_scan_dir "$SCAN_DIR"
    else
        process_single_file "$TARGET_FILE"
    fi

    local result=$?

    # 清理临时目录
    cleanup_temp_dir

    exit $result
}

# 执行主流程
main "$@"
