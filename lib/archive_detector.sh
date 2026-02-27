#!/bin/bash
# =============================================================================
# archive_detector.sh — 压缩包格式检测模块
# 通过文件扩展名 + file 命令双重判断
# =============================================================================

# 通过扩展名判断
_detect_by_extension() {
    local filepath="$1"
    local filename
    filename="$(basename "$filepath")"
    local lower
    lower="$(echo "$filename" | tr '[:upper:]' '[:lower:]')"

    case "$lower" in
        *.tar.gz|*.tgz)   echo "tar.gz" ;;
        *.tar.bz2|*.tbz2) echo "tar.bz2" ;;
        *.tar.xz|*.txz)   echo "tar.xz" ;;
        *.tar)             echo "tar" ;;
        *.zip)             echo "zip" ;;
        *.rpm)             echo "rpm" ;;
        *)                 echo "unknown" ;;
    esac
}

# 通过 file 命令判断
_detect_by_file_command() {
    local filepath="$1"
    local file_output
    file_output="$(file -b "$filepath" 2>/dev/null)"

    case "$file_output" in
        *"gzip compressed"*)
            if [[ "$file_output" == *"tar"* ]]; then
                echo "tar.gz"
            else
                echo "gzip"
            fi
            ;;
        *"bzip2 compressed"*)  echo "tar.bz2" ;;
        *"XZ compressed"*)     echo "tar.xz" ;;
        *"POSIX tar"*)         echo "tar" ;;
        *"Zip archive"*)       echo "zip" ;;
        *"RPM"*)               echo "rpm" ;;
        *)                     echo "unknown" ;;
    esac
}

# 综合检测（对外接口）
# 参数: $1 = 文件路径
# 返回: 格式字符串 (tar.gz / tar.bz2 / tar.xz / tar / zip / rpm / unknown)
detect_archive_type() {
    local filepath="$1"

    if [[ ! -f "$filepath" ]]; then
        log_error "文件不存在: $filepath"
        echo "unknown"
        return 1
    fi

    # 优先使用扩展名
    local type_ext
    type_ext="$(_detect_by_extension "$filepath")"

    # 如果扩展名识别成功，用 file 命令二次确认
    if [[ "$type_ext" != "unknown" ]]; then
        local type_file
        type_file="$(_detect_by_file_command "$filepath")"
        if [[ "$type_file" != "unknown" && "$type_file" != "$type_ext" ]]; then
            log_warn "扩展名检测为 $type_ext，但 file 命令检测为 $type_file，以 file 命令结果为准"
            echo "$type_file"
        else
            echo "$type_ext"
        fi
    else
        # 扩展名无法识别，使用 file 命令
        local type_file
        type_file="$(_detect_by_file_command "$filepath")"
        echo "$type_file"
    fi
}

# 判断文件是否为支持的压缩包
is_supported_archive() {
    local filepath="$1"
    local archive_type
    archive_type="$(detect_archive_type "$filepath")"
    [[ "$archive_type" != "unknown" ]]
}

# 列出目录下所有支持的压缩包
list_archives_in_dir() {
    local dir="$1"
    local found=0

    if [[ ! -d "$dir" ]]; then
        log_error "目录不存在: $dir"
        return 1
    fi

    while IFS= read -r -d '' file; do
        if is_supported_archive "$file"; then
            echo "$file"
            ((found++))
        fi
    done < <(find "$dir" -maxdepth 1 -type f -print0 2>/dev/null)

    if [[ $found -eq 0 ]]; then
        log_warn "在 $dir 中未找到支持的压缩包"
        return 1
    fi

    return 0
}
