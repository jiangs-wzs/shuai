#!/bin/bash
# =============================================================================
# service_identifier.sh — 服务类型识别模块
# 通过文件名关键字 + 解压后目录结构双重匹配
# =============================================================================

# 加载服务规则（依赖 service_rules.conf 已被 source）

# 通过文件名关键字识别服务
# 参数: $1 = 文件名
# 返回: 匹配到的服务名或 "unknown"
identify_service_by_filename() {
    local filename="$1"
    local lower_filename
    lower_filename="$(echo "$filename" | tr '[:upper:]' '[:lower:]')"

    for rule in "${SERVICE_RULES[@]}"; do
        IFS='|' read -r svc_name keywords _ _ _ _ _ <<< "$rule"
        IFS=',' read -ra keyword_arr <<< "$keywords"
        for kw in "${keyword_arr[@]}"; do
            if [[ "$lower_filename" == *"$kw"* ]]; then
                echo "$svc_name"
                return 0
            fi
        done
    done

    echo "unknown"
    return 1
}

# 通过解压后的目录结构识别服务
# 参数: $1 = 解压后的目录路径
# 返回: 匹配到的服务名或 "unknown"
identify_service_by_content() {
    local extracted_dir="$1"

    if [[ ! -d "$extracted_dir" ]]; then
        echo "unknown"
        return 1
    fi

    for rule in "${SERVICE_RULES[@]}"; do
        IFS='|' read -r svc_name _ signatures _ _ _ _ <<< "$rule"
        IFS=',' read -ra sig_arr <<< "$signatures"

        local match_count=0
        local total=${#sig_arr[@]}

        for sig in "${sig_arr[@]}"; do
            if [[ -e "$extracted_dir/$sig" ]]; then
                ((match_count++))
            fi
        done

        # 如果匹配到至少一半的特征文件，认为是该服务
        local threshold=$(( (total + 1) / 2 ))
        if [[ $match_count -ge $threshold ]]; then
            echo "$svc_name"
            return 0
        fi
    done

    echo "unknown"
    return 1
}

# 综合识别（对外接口）
# 参数: $1 = 文件路径, $2 = 解压后目录（可选）
# 返回: 服务名
identify_service() {
    local filepath="$1"
    local extracted_dir="$2"
    local filename
    filename="$(basename "$filepath")"

    log_step "正在识别服务类型..."

    # 第一步：文件名匹配
    local svc_by_name
    svc_by_name="$(identify_service_by_filename "$filename")"

    if [[ "$svc_by_name" != "unknown" ]]; then
        log_info "文件名匹配到服务: $svc_by_name"
    fi

    # 第二步：目录结构匹配
    local svc_by_content="unknown"
    if [[ -n "$extracted_dir" && -d "$extracted_dir" ]]; then
        svc_by_content="$(identify_service_by_content "$extracted_dir")"
        if [[ "$svc_by_content" != "unknown" ]]; then
            log_info "目录结构匹配到服务: $svc_by_content"
        fi
    fi

    # 综合判断
    if [[ "$svc_by_name" != "unknown" && "$svc_by_content" != "unknown" ]]; then
        if [[ "$svc_by_name" == "$svc_by_content" ]]; then
            log_success "双重匹配确认服务: $svc_by_name"
            echo "$svc_by_name"
        else
            log_warn "文件名识别为 $svc_by_name，目录结构识别为 $svc_by_content"
            log_warn "优先使用目录结构识别结果: $svc_by_content"
            echo "$svc_by_content"
        fi
    elif [[ "$svc_by_content" != "unknown" ]]; then
        echo "$svc_by_content"
    elif [[ "$svc_by_name" != "unknown" ]]; then
        echo "$svc_by_name"
    else
        log_warn "无法自动识别服务类型"
        echo "unknown"
        return 1
    fi

    return 0
}

# 获取服务对应的规则详情
# 参数: $1 = 服务名
# 返回: 规则字符串
get_service_rule() {
    local service_name="$1"
    for rule in "${SERVICE_RULES[@]}"; do
        IFS='|' read -r svc_name _ _ _ _ _ _ <<< "$rule"
        if [[ "$svc_name" == "$service_name" ]]; then
            echo "$rule"
            return 0
        fi
    done
    return 1
}

# 解析规则字段的辅助函数
get_rule_field() {
    local rule="$1"
    local field_index="$2"
    echo "$rule" | cut -d'|' -f"$field_index"
}
