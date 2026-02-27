#!/bin/bash
# =============================================================================
# systemd_generator.sh — systemd 服务单元文件生成模块
# =============================================================================

# 生成 systemd unit 文件
# 参数:
#   $1 = 服务名
#   $2 = 可执行文件路径
#   $3 = 工作目录
#   $4 = 运行用户
#   $5 = 服务描述
#   $6 = 额外的 ExecStart 参数 (可选)
generate_systemd_unit() {
    local service_name="$1"
    local exec_path="$2"
    local work_dir="$3"
    local run_user="$4"
    local description="${5:-$service_name service}"
    local exec_args="${6:-}"
    local unit_file="${SYSTEMD_UNIT_DIR:-/etc/systemd/system}/${service_name}.service"

    log_step "生成 systemd unit 文件: $unit_file"

    # 根据服务类型生成不同的配置
    local exec_start="$exec_path"
    local exec_start_pre=""
    local exec_stop=""
    local type="simple"
    local environment=""
    local limit_nofile="65536"
    local restart="on-failure"
    local restart_sec="5"

    # 服务定制化配置
    case "$service_name" in
        nginx)
            type="forking"
            exec_start="$exec_path"
            exec_stop="$exec_path -s stop"
            exec_start_pre="$exec_path -t"
            ;;
        mysql)
            type="forking"
            exec_start="$work_dir/bin/mysqld_safe --user=$run_user"
            ;;
        redis)
            exec_start="$exec_path $work_dir/conf/redis.conf"
            ;;
        postgresql|opengauss)
            type="forking"
            exec_start="$work_dir/bin/pg_ctl start -D $work_dir/data -l $work_dir/logfile"
            exec_stop="$work_dir/bin/pg_ctl stop -D $work_dir/data"
            environment="PGDATA=$work_dir/data"
            ;;
        tomcat)
            type="forking"
            exec_start="$work_dir/bin/startup.sh"
            exec_stop="$work_dir/bin/shutdown.sh"
            environment="JAVA_HOME=/usr/lib/jvm/java CATALINA_HOME=$work_dir"
            ;;
        elasticsearch)
            exec_start="$exec_path"
            environment="ES_HOME=$work_dir ES_PATH_CONF=$work_dir/config"
            limit_nofile="131072"
            ;;
        kafka)
            exec_start="$work_dir/bin/kafka-server-start.sh $work_dir/config/server.properties"
            ;;
        zookeeper)
            exec_start="$work_dir/bin/zkServer.sh start-foreground"
            ;;
        mongodb)
            exec_start="$exec_path --config $work_dir/conf/mongod.conf"
            type="forking"
            ;;
    esac

    [[ -n "$exec_args" ]] && exec_start="$exec_start $exec_args"

    # 写入 unit 文件
    cat > "$unit_file" << UNIT_EOF
[Unit]
Description=${description}
After=network.target
Wants=network-online.target

[Service]
Type=${type}
User=${run_user}
Group=${run_user}
WorkingDirectory=${work_dir}
ExecStart=${exec_start}
UNIT_EOF

    [[ -n "$exec_start_pre" ]] && echo "ExecStartPre=${exec_start_pre}" >> "$unit_file"
    [[ -n "$exec_stop" ]] && echo "ExecStop=${exec_stop}" >> "$unit_file"
    [[ -n "$environment" ]] && echo "Environment=${environment}" >> "$unit_file"

    cat >> "$unit_file" << UNIT_EOF2
LimitNOFILE=${limit_nofile}
Restart=${restart}
RestartSec=${restart_sec}

[Install]
WantedBy=multi-user.target
UNIT_EOF2

    chmod 644 "$unit_file"
    log_success "systemd unit 文件已生成: $unit_file"

    # 重载 systemd
    systemctl daemon-reload 2>/dev/null
    log_info "已执行 systemctl daemon-reload"

    return 0
}

# 启用服务
enable_service() {
    local service_name="$1"
    log_info "启用服务: $service_name"
    systemctl enable "${service_name}.service" 2>&1
    if [[ $? -eq 0 ]]; then
        log_success "服务 $service_name 已设为开机自启"
    else
        log_warn "启用服务 $service_name 失败"
    fi
}

# 启动服务
start_service() {
    local service_name="$1"
    log_info "启动服务: $service_name"
    systemctl start "${service_name}.service" 2>&1
    if [[ $? -eq 0 ]]; then
        log_success "服务 $service_name 已启动"
    else
        log_error "启动服务 $service_name 失败"
        systemctl status "${service_name}.service" --no-pager 2>&1
        return 1
    fi
}

# 显示服务状态
show_service_status() {
    local service_name="$1"
    echo ""
    print_separator
    log_step "服务状态: $service_name"
    systemctl status "${service_name}.service" --no-pager 2>&1
    print_separator
}
