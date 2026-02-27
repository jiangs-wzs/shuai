# Auto Service Installer 🚀

<p align="center">
  <b>openEuler 24.03 LTS SP3 · 自动识别服务压缩包 · 一键解压安装</b>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/OS-openEuler%2024.03%20LTS%20SP3-blue" alt="OS">
  <img src="https://img.shields.io/badge/Language-Bash-green" alt="Language">
  <img src="https://img.shields.io/badge/Version-1.0.0-orange" alt="Version">
  <img src="https://img.shields.io/badge/License-MIT-yellow" alt="License">
</p>

---

## 📖 这是什么？

一个运行在 **openEuler 24.03 LTS SP3** 上的 Bash 插件。

你只需要把服务压缩包（比如 Nginx、Redis、MySQL 等）丢给它，它就能自动完成：

1. **识别** 压缩包是什么格式（tar.gz / zip / rpm 等）
2. **解压** 到临时目录
3. **判断** 这是什么服务（通过文件名 + 目录结构双重匹配）
4. **安装** 部署到 `/usr/local/<服务名>/`
5. **配置** 自动生成 systemd 服务文件，开机自启

---

## ✨ 功能一览

| 功能 | 说明 |
|------|------|
| 🔍 格式自动识别 | 支持 `.tar.gz` `.tar.bz2` `.tar.xz` `.zip` `.rpm` |
| 🧠 服务智能识别 | 文件名关键字 + 解压后目录结构双重匹配 |
| ⚙️ 一键安装 | 自动部署二进制文件、创建用户、设置权限 |
| 🔧 systemd 集成 | 自动生成 unit 文件，daemon-reload，enable 服务 |
| 📋 批量安装 | `--scan` 扫描整个目录，一次处理所有压缩包 |
| 👀 预览模式 | `--dry-run` 只分析不安装，安全确认 |

### 支持的服务

| 服务 | 关键字 | 默认端口 | 运行用户 |
|------|--------|----------|----------|
| Nginx | nginx | 80 | nginx |
| MySQL / MariaDB | mysql, mariadb | 3306 | mysql |
| Redis | redis | 6379 | redis |
| PostgreSQL | postgresql, pgsql | 5432 | postgres |
| openGauss | opengauss, gaussdb | 5432 | omm |
| Tomcat | tomcat | 8080 | tomcat |
| Elasticsearch | elasticsearch | 9200 | elasticsearch |
| Kafka | kafka | 9092 | kafka |
| ZooKeeper | zookeeper | 2181 | zookeeper |
| MongoDB | mongo, mongodb | 27017 | mongod |

---

## 🚀 快速开始

### 1. 获取插件

```bash
git clone https://github.com/jiangs-wzs/shuai.git
cd shuai
chmod +x "service installation.sh"
```

### 2. 查看帮助

```bash
./"service installation.sh" --help
```

### 3. 预览（不安装）

```bash
sudo ./"service installation.sh" --dry-run /root/nginx-1.24.0.tar.gz
```

### 4. 正式安装

```bash
sudo ./"service installation.sh" /root/nginx-1.24.0.tar.gz
```

### 5. 批量安装

```bash
sudo ./"service installation.sh" --scan /root/packages/
```

---

## 📘 详细使用教程

### 第一步：环境准备

**系统要求：** openEuler 24.03 LTS SP3

```bash
# 确认系统版本
cat /etc/openEuler-release

# 确认是 root 用户（安装时需要）
whoami
# 如果不是 root，请执行：sudo -i
```

### 第二步：安装插件

```bash
# 方法一：从 GitHub 克隆
git clone https://github.com/jiangs-wzs/shuai.git
cd shuai

# 方法二：直接下载解压
# 从 GitHub 页面下载 ZIP 后解压

# 赋予执行权限
chmod +x "service installation.sh"

# 验证安装成功
./"service installation.sh" --version
# 输出：Auto Service Installer v1.0.0
```

### 第三步：准备你的服务压缩包

把要安装的压缩包上传到服务器：

```bash
# 在本地电脑上执行（把 IP 换成你服务器的 IP）
scp nginx-1.24.0.tar.gz root@你的服务器IP:/root/packages/
```

### 第四步：预览识别结果（推荐先做）

```bash
sudo ./"service installation.sh" --dry-run /root/packages/nginx-1.24.0.tar.gz
```

输出示例：

```
════════════════════════════════════════════════════════════
  Auto Service Installer — openEuler 24.03 LTS SP3
════════════════════════════════════════════════════════════

>>> 步骤 1/4 — 检测压缩包格式
[OK]    格式识别: tar.gz

>>> 步骤 2/4 — 解压文件
[OK]    解压完成

>>> 步骤 3/4 — 识别服务类型
[INFO]  文件名匹配到服务: nginx
[INFO]  目录结构匹配到服务: nginx
[OK]    双重匹配确认服务: nginx

════════════════════════════════════════════════════════════
  识别结果摘要
════════════════════════════════════════════════════════════
  文件:     nginx-1.24.0.tar.gz
  格式:     tar.gz
  服务:     nginx
  端口:     80
  用户:     nginx
  描述:     Nginx HTTP Server
════════════════════════════════════════════════════════════

[INFO]  预览模式 — 不执行实际安装
```

### 第五步：正式安装

```bash
# 交互式安装（会询问确认）
sudo ./"service installation.sh" /root/packages/nginx-1.24.0.tar.gz

# 或者跳过确认直接安装
sudo ./"service installation.sh" -y /root/packages/nginx-1.24.0.tar.gz
```

安装完成后你会看到：

```
════════════════════════════════════════════════════════════
  ✔ 服务 nginx 安装完成!
════════════════════════════════════════════════════════════

  常用命令:
    systemctl start   nginx   # 启动服务
    systemctl stop    nginx   # 停止服务
    systemctl status  nginx   # 查看状态
    systemctl restart nginx   # 重启服务
    journalctl -u     nginx   # 查看日志
```

### 第六步：管理已安装的服务

```bash
systemctl start nginx      # 启动
systemctl stop nginx       # 停止
systemctl status nginx     # 看状态
systemctl restart nginx    # 重启
journalctl -u nginx        # 看日志
systemctl enable nginx     # 开机自启
systemctl disable nginx    # 取消开机自启
```

---

## 🔧 命令参考

```
用法:
    ./"service installation.sh" [选项] <压缩包文件>
    ./"service installation.sh" --scan <目录>
```

| 选项 | 说明 |
|------|------|
| `-h`, `--help` | 显示帮助信息 |
| `-v`, `--version` | 显示版本号 |
| `-d`, `--dry-run` | 预览模式，只分析不安装 |
| `-s`, `--scan <目录>` | 扫描目录下所有压缩包，逐一安装 |
| `-y`, `--yes` | 跳过确认，直接安装 |
| `-n`, `--no-enable` | 安装后不自动启用开机自启 |

---

## 📁 项目结构

```
.
├── service installation.sh    # 主入口脚本
├── conf/
│   ├── config.conf            # 全局配置（安装路径、日志路径等）
│   └── service_rules.conf     # 服务识别规则定义
├── lib/
│   ├── utils.sh               # 公共工具（日志、权限检查等）
│   ├── archive_detector.sh    # 压缩包格式检测
│   ├── extractor.sh           # 解压模块
│   ├── service_identifier.sh  # 服务识别（双重匹配）
│   ├── installer.sh           # 安装部署（RPM / 二进制）
│   └── systemd_generator.sh   # systemd unit 文件生成
├── 使用操作手册.md              # 中文详细操作手册
├── demo.html                   # 交互式演示幻灯片
└── README.md                   # 本文件
```

---

## ⚙️ 自定义配置

### 修改安装路径

编辑 `conf/config.conf`：

```bash
# 默认安装到 /usr/local/<服务名>/
INSTALL_BASE_DIR="/usr/local"

# 修改为你想要的路径，例如：
INSTALL_BASE_DIR="/data/services"
```

### 安装后自动启动

```bash
# 默认只 enable（开机自启），不立即启动
AUTO_ENABLE_SERVICE="true"
AUTO_START_SERVICE="false"

# 改为安装后立即启动：
AUTO_START_SERVICE="true"
```

### 添加新的服务识别规则

编辑 `conf/service_rules.conf`，在 `SERVICE_RULES` 数组中添加一行：

```bash
# 格式：服务名|文件名关键字|特征文件|可执行文件|端口|用户|描述
"nacos|nacos|bin/startup.sh,conf/application.properties|bin/startup.sh|8848|nacos|Nacos Service Discovery"
```

---

## ❓ 常见问题

<details>
<summary><b>提示"此脚本需要 root 权限运行"</b></summary>

在命令前加 `sudo`，或先切换到 root：

```bash
sudo ./"service installation.sh" /path/to/package.tar.gz
# 或
sudo -i
```

</details>

<details>
<summary><b>提示"不支持的文件格式"</b></summary>

确认文件格式是：`.tar.gz` `.tar.bz2` `.tar.xz` `.zip` `.rpm`

```bash
# 用 file 命令检查文件是否损坏
file /path/to/your-package.tar.gz
```

</details>

<details>
<summary><b>提示"无法自动识别此压缩包中的服务"</b></summary>

压缩包可能不在已知服务列表中。解决方案：

1. 先用 `--dry-run` 查看解压后的目录结构
2. 在 `conf/service_rules.conf` 中添加对应规则

</details>

<details>
<summary><b>安装成功但服务启动失败</b></summary>

```bash
# 查看详细错误
systemctl status <服务名>
journalctl -u <服务名>

# 常见原因：
# 1. 端口冲突：netstat -tlnp | grep <端口号>
# 2. 配置文件问题
# 3. 权限问题
```

</details>

<details>
<summary><b>如何卸载已安装的服务？</b></summary>

```bash
# 1. 停止并禁用
systemctl stop nginx
systemctl disable nginx

# 2. 删除 systemd 文件
rm /etc/systemd/system/nginx.service
systemctl daemon-reload

# 3. 删除安装目录
rm -rf /usr/local/nginx

# 4.（可选）删除用户
userdel nginx
```

</details>

---

## 📄 工作原理

```
压缩包文件
    │
    ▼
┌──────────────────┐
│  格式检测          │  扩展名 + file 命令双重判断
│  archive_detector │
└──────┬───────────┘
       ▼
┌──────────────────┐
│  解压             │  tar / unzip / rpm2cpio
│  extractor        │
└──────┬───────────┘
       ▼
┌──────────────────┐
│  服务识别          │  文件名关键字 + 目录特征文件匹配
│  service_identifier│
└──────┬───────────┘
       ▼
┌──────────────────┐
│  安装部署          │  RPM → dnf/rpm 安装
│  installer        │  二进制 → 拷贝 + 创建用户 + 设权限
└──────┬───────────┘
       ▼
┌──────────────────┐
│  systemd 注册     │  生成 unit 文件 → daemon-reload → enable
│  systemd_generator│
└──────────────────┘
```

---

## 📋 操作日志

所有安装操作都记录在：

```bash
cat /var/log/auto-service-installer.log
```

---

## 🤝 Contributing

欢迎提交 Issue 和 Pull Request！

如需添加新的服务支持，只需在 `conf/service_rules.conf` 中添加规则即可。

---

## 📜 License

MIT License
