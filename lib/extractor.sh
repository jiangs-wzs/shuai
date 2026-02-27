#!/bin/bash
# =============================================================================
# extractor.sh — 解压模块
# 根据压缩包格式调用对应的解压命令
# =============================================================================

# 解压压缩包
# 参数: $1 = 文件路径, $2 = 目标目录
# 返回: 0=成功, 1=失败
extract_archive() {
    local filepath="$1"
    local dest_dir="$2"
    local archive_type

    archive_type="$(detect_archive_type "$filepath")"

    if [[ -z "$dest_dir" ]]; then
        dest_dir="$(create_temp_dir)/$(basename "$filepath" | sed 's/\.[^.]*$//')"
    fi

    mkdir -p "$dest_dir"

    log_info "解压 $filepath → $dest_dir (格式: $archive_type)"

    case "$archive_type" in
        tar.gz)
            tar -xzf "$filepath" -C "$dest_dir" 2>&1
            ;;
        tar.bz2)
            tar -xjf "$filepath" -C "$dest_dir" 2>&1
            ;;
        tar.xz)
            tar -xJf "$filepath" -C "$dest_dir" 2>&1
            ;;
        tar)
            tar -xf "$filepath" -C "$dest_dir" 2>&1
            ;;
        zip)
            if ! check_dependency "unzip"; then
                log_error "未安装 unzip，无法解压 .zip 文件"
                return 1
            fi
            unzip -o "$filepath" -d "$dest_dir" 2>&1
            ;;
        rpm)
            # RPM 不需要解压到目录，跳过
            log_info "RPM 格式无需预解压，将直接安装"
            echo "$filepath" > "$dest_dir/.rpm_source"
            return 0
            ;;
        *)
            log_error "不支持的压缩包格式: $archive_type"
            return 1
            ;;
    esac

    if [[ $? -ne 0 ]]; then
        log_error "解压失败: $filepath"
        return 1
    fi

    # 处理单层目录嵌套（很多 tar 包解压后会在目录下再有一层）
    local items
    items=($(ls -A "$dest_dir" 2>/dev/null))
    if [[ ${#items[@]} -eq 1 && -d "$dest_dir/${items[0]}" ]]; then
        local inner_dir="$dest_dir/${items[0]}"
        log_info "检测到单层目录嵌套: ${items[0]}，自动展平"
        # 将内层目录内容移到外层
        local real_dest="${dest_dir}_real"
        mv "$inner_dir" "$real_dest"
        rm -rf "$dest_dir"
        mv "$real_dest" "$dest_dir"
    fi

    log_success "解压完成: $dest_dir"
    echo "$dest_dir"
    return 0
}

# 获取解压后的目录路径
get_extract_dir() {
    local filepath="$1"
    local base_name
    base_name="$(basename "$filepath")"
    # 移除所有压缩扩展名
    base_name="$(echo "$base_name" | sed -E 's/\.(tar\.(gz|bz2|xz)|tgz|tbz2|txz|zip|rpm)$//')"
    echo "${TEMP_DIR:-/tmp/auto-service-installer}/$base_name"
}
