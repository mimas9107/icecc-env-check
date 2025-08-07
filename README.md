
# icecc分散式編譯在內部網路建構

---

## ✅ **目前成功完成的技術重點整理**

### 🎯 **目標**

透過 **Raspberry Pi 4A（主控）** 建立 Icecream 分散式編譯環境，讓內部多部 ARM 裝置與 x86 筆電協同參與 `.cpp → .o` 編譯任務，作為未來大型專案（如 OpenCV）分散編譯的實驗基礎。

---

### 📂 **硬體設備角色劃分**

| 裝置                 | 架構      | OS / Kernel            | 功能角色                               |
| ------------------ | ------- | ---------------------- | ---------------------------------- |
| **RPi4A**          | aarch64 | Raspberry Pi OS / 6.12 | **主控端 + icecc-scheduler / iceccd** |
| **RPi4B**          | aarch64 | Raspberry Pi OS / 6.12 | iceccd worker                      |
| **RPi3B+**         | aarch64 | Raspberry Pi OS / 6.12 | iceccd worker                      |
| **OrangePi 4 LTS** | aarch64 | Armbian / 6.12         | iceccd worker                      |
| **S912 Box**       | aarch64 | Armbian / 6.12         | iceccd worker                      |
| **x86\_64 筆電 1**   | x86\_64 | Ubuntu 22.04           | iceccd worker                      |
| **x86\_64 筆電 2**   | x86\_64 | Debian 12              | iceccd worker                      |

---

### 🌐 **網路結構與目的**

| Interface | 用途                         | 網段           |
| --------- | -------------------------- | ------------ |
| **wlan0** | 接入家用內部網路 / LAN 成員          | 192.168.1.x  |
| **eth0**  | 提供 192.168.88.x DHCP 給內部裝置 | 192.168.88.x |
| **usb0**  | 連結手機 / 分享器對外 NAT           | DHCP 外網      |

---

### 🔥 **防火牆 (iptables) 核心調整重點**

#### ✅ **目標：讓內部 LAN (wlan0 / eth0) 能正常進行 Icecream 分散式通訊**

```bash
## 允許 wlan0 給內部 LAN ICECC Scheduler / Daemon 用 port
iptables -A INPUT -i wlan0 -p tcp --dport 10245 -j ACCEPT
iptables -A INPUT -i wlan0 -p tcp --dport 8765 -j ACCEPT
iptables -A INPUT -i wlan0 -p tcp -m state --state ESTABLISHED,RELATED -j ACCEPT
```

#### ✅ **usb0 保留原本限制規則，作為對外出口用途**

* UDP / TCP flood 限速
* ICMP ping 限制
* port scan (23/445/135) 封鎖

#### ✅ **eth0 內部網路不需特別封鎖，維持原本 DHCP 功能**

---

### 🛠 **目前確認成功成果**

#### ✅ **Raspberry Pi 4A**

* 成功從 wlan0 連入家用分享器成為內網成員
* 成功透過 **icecc-scheduler / iceccd** 啟用服務
* **內部其他設備 / 筆電已可透過 icemon 成功看到 RPi4A Scheduler / Worker 狀態**

---

### 📁 **目錄規劃**

* **/mnt/icecc-obj/**：作為所有 `.o` / `.a` 編譯結果集中存放目錄（NFS / SMB 可用於共用給 ARM 其他裝置）

---

### 🔑 **核心技術重點**

#### ✅ 正確認知 Icecc 架構

* `scheduler`: 統一分配
* `iceccd`: worker，負責 `cpp → o`
* port: **10245 (scheduler)** / **8765 (daemon)**

#### ✅ iptables 順序原則

1️⃣ 必要 port 先允許
2️⃣ ESTABLISHED / RELATED 允許
3️⃣ flood / 掃描限制最後補

---

### 🚩 **目前成果階段的穩健性**

| 項目                             | 狀態 |
| ------------------------------ | -- |
| RPi4A 能穩定作為 LAN 成員             | ✅  |
| RPi4A 能穩定當作 Scheduler / Worker | ✅  |
| 內部其他電腦可透過 icemon 看見服務          | ✅  |
| 防火牆規則符合分工用途                    | ✅  |
| 分散式 `.cpp → .o` 準備妥當           | ✅  |

---

### 🔮 **後續你可以考慮的擴充方向**

1️⃣ 幫每個架構（x86 / arm）產出正確的 ICECC\_VERSION（跨架構參與策略）
2️⃣ 測試共享 `.o` 產物是否影響大型專案 link 效率（OpenCV 之類）
3️⃣ 建立更系統化的 build 流程（自動 `.o` 統一存 / 再 link）
4️⃣ NFS / SMB 共享測試與效能觀察

---

# 編譯環境
* icecc-scheduler不一定要跟 worker的機器同一部, 同一部也可以, 以下圖是以 x86_64筆電當作 icecc-scheduler, 而編譯任務發起是 rpi08,
![圖片](https://hackmd.io/_uploads/ryN9AOMUll.png)

* 各個 worker要先設定好 編譯包
```bash
icecc --build-native
```
會產生一個 [hash code].tar.gz的 tarball. 再將這個 tarball分別 copy到各個 worker, 看網路上是說 各個 worker的 iceccd會自動判斷有沒有那個 tarball存在, 會自己傳遞給其他 worker, 我是各自指定.

* 各自的 worker要設定環境變數： 
將 tarball的檔案路徑指定給 ICECC_VERSION環境變數,並且路徑也要直接讓 icecc自己 wrapper得到, 也就是 /usr/lib/icecc/bin要設定到路徑變數開頭. 
```bash
export ICECC_VERSION=/opt/icecc/aarch64-toolchain.tar.gz
export PATH=/usr/lib/icecc/bin:$PATH
export CC=icecc
export CXX=icec++
```
CC/CXX 應該是對 cmake可以生效, 讓 cmake在建立 build環境是可以吃到 icecc/icec++

* 這樣就可以開始編譯
```bash
make -j[執行緒數量] 
```
* 可以用 icemon在桌面環境看狀態...

## PS:
這次用 opencv來測試
rpi08 是 raspberry pi4 8GB主任務機下達 make -j18, 以往用一台機器要至少 3~4小時才 build得完, 現在 18顆 cpu執行緒只要 45~50分鐘. 


## * Check script

```bash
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


```
