#!/bin/bash
# =============================================================================
# installer.sh — 安装模块
# 支持 RPM 直接安装和二进制包部署
# =============================================================================

# RPM 安装
# 参数: $1 = RPM 文件路径
install_rpm() {
    local rpm_file="$1"

    log_step "安装 RPM 包: $rpm_file"

    # 检查是否已安装
    local pkg_name
    pkg_name="$(rpm -qp --queryformat '%{NAME}' "$rpm_file" 2>/dev/null)"

    if rpm -q "$pkg_name" &>/dev/null; then
        log_warn "包 $pkg_name 已安装，升级安装..."
        rpm -Uvh "$rpm_file" 2>&1
    else
        # 优先使用 dnf，回退到 rpm
        if check_dependency "dnf"; then
            dnf localinstall -y "$rpm_file" 2>&1
        else
            rpm -ivh "$rpm_file" 2>&1
        fi
    fi

    if [[ $? -eq 0 ]]; then
        log_success "RPM 包安装成功: $pkg_name"
        return 0
    else
        log_error "RPM 包安装失败: $rpm_file"
        return 1
    fi
}

# 二进制包安装（部署到 INSTALL_BASE_DIR）
# 参数: $1 = 解压后目录, $2 = 服务名
install_binary() {
    local extracted_dir="$1"
    local service_name="$2"
    local install_dir="${INSTALL_BASE_DIR:-/usr/local}/${service_name}"

    log_step "安装二进制服务: $service_name → $install_dir"

    # 如果目标目录已存在，备份
    if [[ -d "$install_dir" ]]; then
        local backup_dir="${install_dir}.bak.$(date +%Y%m%d%H%M%S)"
        log_warn "目标目录已存在，备份为: $backup_dir"
        mv "$install_dir" "$backup_dir"
    fi

    # 复制文件
    cp -a "$extracted_dir" "$install_dir"
    if [[ $? -ne 0 ]]; then
        log_error "文件复制失败"
        return 1
    fi

    # 获取服务规则
    local rule
    rule="$(get_service_rule "$service_name")"
    if [[ -z "$rule" ]]; then
        log_warn "未找到 $service_name 的服务规则，使用默认配置"
        local run_user="${DEFAULT_SERVICE_USER:-root}"
        local binary_path=""
        local description="$service_name service"
    else
        local run_user
        run_user="$(get_rule_field "$rule" 6)"
        local binary_path
        binary_path="$(get_rule_field "$rule" 4)"
        local description
        description="$(get_rule_field "$rule" 7)"
    fi

    # 创建运行用户
    if [[ "$run_user" != "root" ]]; then
        ensure_user_exists "$run_user"
    fi

    # 设置权限
    chown -R "${run_user}:${run_user}" "$install_dir" 2>/dev/null
    chmod -R 755 "$install_dir" 2>/dev/null

    # 设置可执行文件权限
    if [[ -n "$binary_path" && -f "$install_dir/$binary_path" ]]; then
        chmod +x "$install_dir/$binary_path"
        log_info "已设置可执行权限: $install_dir/$binary_path"
    fi

    # 创建数据目录、日志目录（部分服务需要）
    case "$service_name" in
        mysql)
            mkdir -p "$install_dir/data" "$install_dir/logs"
            chown -R "$run_user:$run_user" "$install_dir/data" "$install_dir/logs"
            ;;
        postgresql|opengauss)
            mkdir -p "$install_dir/data" "$install_dir/logs"
            chown -R "$run_user:$run_user" "$install_dir/data" "$install_dir/logs"
            ;;
        redis)
            mkdir -p "$install_dir/data" "$install_dir/logs" "$install_dir/conf"
            # 如果没有默认配置文件，创建一个
            if [[ ! -f "$install_dir/conf/redis.conf" ]]; then
                if [[ -f "$install_dir/redis.conf" ]]; then
                    mv "$install_dir/redis.conf" "$install_dir/conf/redis.conf"
                fi
            fi
            chown -R "$run_user:$run_user" "$install_dir"
            ;;
        nginx)
            mkdir -p "$install_dir/logs" "/var/cache/nginx"
            chown -R "$run_user:$run_user" "$install_dir/logs" "/var/cache/nginx"
            ;;
        elasticsearch)
            mkdir -p "$install_dir/data" "$install_dir/logs"
            chown -R "$run_user:$run_user" "$install_dir"
            ;;
        mongodb)
            mkdir -p "$install_dir/data" "$install_dir/logs" "$install_dir/conf"
            chown -R "$run_user:$run_user" "$install_dir"
            ;;
    esac

    # 生成 systemd unit 文件
    local exec_full_path="$install_dir/$binary_path"
    generate_systemd_unit "$service_name" "$exec_full_path" "$install_dir" "$run_user" "$description"

    # 自动启用
    if [[ "${AUTO_ENABLE_SERVICE}" == "true" ]]; then
        enable_service "$service_name"
    fi

    # 自动启动
    if [[ "${AUTO_START_SERVICE}" == "true" ]]; then
        start_service "$service_name"
    fi

    log_success "服务 $service_name 安装完成"
    echo ""
    log_info "安装目录: $install_dir"
    log_info "运行用户: $run_user"
    [[ -n "$binary_path" ]] && log_info "可执行文件: $install_dir/$binary_path"

    return 0
}

# 统一安装入口
# 参数: $1 = 文件路径, $2 = 格式类型, $3 = 服务名, $4 = 解压目录
install_service() {
    local filepath="$1"
    local archive_type="$2"
    local service_name="$3"
    local extracted_dir="$4"

    print_separator
    log_step "开始安装服务: $service_name (格式: $archive_type)"
    print_separator

    if [[ "$archive_type" == "rpm" ]]; then
        install_rpm "$filepath"
    else
        if [[ -z "$extracted_dir" || ! -d "$extracted_dir" ]]; then
            log_error "解压目录不存在: $extracted_dir"
            return 1
        fi
        install_binary "$extracted_dir" "$service_name"
    fi

    return $?
}
