#!/bin/bash

# Icecc Auto-Deployment Script
# 適用於 Debian 12 及 Ubuntu 22.04
# 功能：自動檢測主機類型、配置 Icecc 環境、同步報告

set -e

# =============================
# 使用者變數設定
# =============================
SCHEDULER_HOST="YOUR IP"  # 請修改為你的 Scheduler 主機 IP
REMOTE_LOG_DIR="/tmp/icecc_reports"  # Scheduler 端報告儲存路徑
NETWORK_INTERFACE="$(ip -o -4 route show to default | awk '{print $5}')"
LOG_FILE="/tmp/icecc_setup_report.txt"

# =============================
# 清除舊的檢查報告
# =============================
echo "" > "$LOG_FILE"

# =============================
# 必要工具安裝
# =============================
echo "Installing necessary packages..." | tee -a "$LOG_FILE"
sudo apt update
sudo apt install -y ufw telnet icecc

# =============================
# 檢測是否為 Scheduler
# =============================
IS_SCHEDULER=false
if hostname -I | grep -q "$SCHEDULER_HOST"; then
    IS_SCHEDULER=true
fi

echo "Host IP Address: $(hostname -I)" | tee -a "$LOG_FILE"
echo "Scheduler Host: $SCHEDULER_HOST" | tee -a "$LOG_FILE"
echo "Is Scheduler: $IS_SCHEDULER" | tee -a "$LOG_FILE"

# =============================
# 防火牆設定
# =============================
echo "Configuring firewall rules..." | tee -a "$LOG_FILE"
sudo ufw allow 10245/tcp
sudo ufw allow 8765/tcp
sudo ufw reload

echo "Firewall status:" | tee -a "$LOG_FILE"
sudo ufw status | grep -E "10245|8765" | tee -a "$LOG_FILE"

# =============================
# 確認服務狀態
# =============================
echo "Checking Icecc services..." | tee -a "$LOG_FILE"
systemctl is-active --quiet iceccd && echo "iceccd is running." | tee -a "$LOG_FILE" || echo "iceccd is not running." | tee -a "$LOG_FILE"
systemctl is-active --quiet icecc-scheduler && echo "icecc-scheduler is running." | tee -a "$LOG_FILE"

# 啟動 Scheduler
if [ "$IS_SCHEDULER" = true ]; then
    sudo systemctl enable --now icecc-scheduler
    echo "Scheduler service started." | tee -a "$LOG_FILE"
else
    sudo systemctl enable --now iceccd
    echo "Client service started." | tee -a "$LOG_FILE"
fi

# =============================
# 測試 Scheduler 連線
# =============================
echo "Testing connection to scheduler via telnet..." | tee -a "$LOG_FILE"
if command -v telnet &> /dev/null; then
    (echo quit | telnet "$SCHEDULER_HOST" 10245) &>> "$LOG_FILE" && echo "Scheduler connection successful." | tee -a "$LOG_FILE" || echo "Scheduler connection failed." | tee -a "$LOG_FILE"
else
    echo "telnet not installed, skipping connection test." | tee -a "$LOG_FILE"
fi

# =============================
# 同步檔案至 Scheduler 端
# =============================
if [ "$IS_SCHEDULER" = false ]; then
    echo "Syncing log file to scheduler..." | tee -a "$LOG_FILE"
    ssh "$SCHEDULER_HOST" "mkdir -p $REMOTE_LOG_DIR"
    scp "$LOG_FILE" "$SCHEDULER_HOST":"$REMOTE_LOG_DIR/$(hostname)_report.txt"
    echo "Log file synced successfully." | tee -a "$LOG_FILE"
fi

# =============================
# 完成檢查
# =============================
echo "Setup check completed. Review the log file: $LOG_FILE"

export ICECC_SCHEDULER_HOST="YOUR IP"  # 設定為你的 Scheduler主機 IP
export PATH="/usr/lib/icecc/bin:$PATH"

