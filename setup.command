#!/bin/bash
# ============================================================
# HP Designjet T790 44in — macOS 一键配置脚本（公开版）
# 官网驱动/HP Click 自动下载 + SHA-256 校验，不含任何预设地址
# 用法：确保 Mac 与打印机同网，双击本文件
# ============================================================

BASE="$(cd "$(dirname "$0")" && pwd)"
QUEUE="HP_Designjet_T790_44in"
PPD="/Library/Printers/PPDs/Contents/Resources/HP Designjet Driver PCL3.ppd.gz"

UPD_URL="https://ftp.hp.com/pub/softlib/software13/printers/mac26raster/Universal-Raster26_1.dmg"
CLICK_URL="https://ftp.hp.com/pub/softlib/software13/printers/hpdesignjetclick/HPClick-4.14.20.dmg"
UPD_FILE="$BASE/Universal-Raster26_1.dmg"
CLICK_FILE="$BASE/HPClick-4.14.20.dmg"
UPD_SHA="37f69d3fa29d99903f959a4bbfedd2089d7bcb7eb8b7cba448968ff37b4a23db"
CLICK_SHA="1ccb62a037876228cffd15f9c30534283739a311629753110045f1e8657cde91"

log() { echo ""; echo "========== $* =========="; }

log "1/7 输入打印机地址"
echo "请先在打印机面板或路由器中确认 T790 的 IP 地址。"
read -r -p "打印机 IP 地址: " PRINTER_IP
if ! [[ "$PRINTER_IP" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]]; then
  echo "IP 格式不正确，已退出。"; exit 1
fi
nc -z -G 2 "$PRINTER_IP" 9100 >/dev/null 2>&1 \
  && echo "已连通 $PRINTER_IP:9100" \
  || echo "警告：当前未连通 $PRINTER_IP:9100，可继续安装，打印前请确认同网与防火墙设置"

fetch() {
  local url="$1" file="$2" sha="$3" name="$4"
  if [ -f "$file" ] && [ "$(shasum -a 256 "$file" | awk '{print $1}')" = "$sha" ]; then
    echo "复用已校验的 $name：$file"
    return 0
  fi
  echo "从 HP 官网下载 $name ..."
  echo "  $url"
  curl -fL --retry 2 --max-time 1800 -o "$file" "$url" || { echo "下载失败，请检查网络"; exit 1; }
  [ "$(shasum -a 256 "$file" | awk '{print $1}')" = "$sha" ] || { echo "$name 校验失败，请删除后重试"; exit 1; }
  echo "$name 校验通过"
}

log "2/7 获取 HP 官方安装包"
fetch "$UPD_URL" "$UPD_FILE" "$UPD_SHA" "HP DesignJet Mac Raster Driver v59"
fetch "$CLICK_URL" "$CLICK_FILE" "$CLICK_SHA" "HP Click 4.14.20"

log "3/7 安装 HP DesignJet Mac Raster Driver v59（弹一次管理员密码框）"
MNT_UPD="/tmp/t790_upd_mnt"
rm -rf "$MNT_UPD"
hdiutil attach "$UPD_FILE" -nobrowse -quiet -mountpoint "$MNT_UPD"
osascript <<EOF
do shell script "/usr/sbin/installer -pkg '$MNT_UPD/Universal_Raster.pkg' -target /" with administrator privileges
EOF
hdiutil detach "$MNT_UPD" -quiet
[ -f "$PPD" ] || { echo "驱动安装后未找到 PPD：$PPD"; exit 1; }
echo "驱动已就位：$PPD"

log "4/7 配置打印队列（弹一次管理员密码框）"
osascript <<EOF
do shell script "/usr/sbin/lpadmin -p '$QUEUE' -v 'socket://$PRINTER_IP:9100' -P '$PPD' -E && /usr/sbin/lpadmin -p '$QUEUE' -o media=AnsiE && /usr/sbin/lpadmin -d '$QUEUE'" with administrator privileges
EOF
lpoptions -p "$QUEUE" -o media=AnsiE
echo "队列 $QUEUE 已指向 $PRINTER_IP:9100，默认纸张 AnsiE（863.6 x 1117.6 mm）"

log "5/7 清理可能冲突的自定义纸张"
if defaults read com.apple.print.custompapers >/dev/null 2>&1; then
  cp ~/Library/Preferences/com.apple.print.custompapers.plist /tmp/custompapers_backup_$(date +%Y%m%d_%H%M%S).plist
  defaults delete com.apple.print.custompapers
  killall cfprefsd 2>/dev/null
  echo "已清除自定义纸张（原配置已备份到 /tmp）"
else
  echo "无自定义纸张残留"
fi

log "6/7 安装 HP Click 4.14.20 并写入设备配置"
if [ -d "/Applications/HP Click.app" ]; then
  echo "HP Click 已安装，跳过复制"
else
  MNT_CLICK="/tmp/t790_click_mnt"
  rm -rf "$MNT_CLICK"
  hdiutil attach "$CLICK_FILE" -nobrowse -quiet -mountpoint "$MNT_CLICK"
  cp -R "$MNT_CLICK/HP Click.app" "/Applications/HP Click.app"
  hdiutil detach "$MNT_CLICK" -quiet
fi
osascript -e 'tell application "HP Click" to quit' >/dev/null 2>&1 || true
mkdir -p ~/Library/Application\ Support/hpclick
cat > ~/Library/Application\ Support/hpclick/printers.json <<EOF
{
  "printers": [
    {
      "address": "$PRINTER_IP",
      "displayName": "HP Designjet T790 44in",
      "family": "T790",
      "icon": "t790"
    }
  ]
}
EOF
cat > ~/Library/Application\ Support/hpclick/printersettings.json <<EOF
{
  "address": "$PRINTER_IP",
  "inputId": null,
  "printerSettings": [
    {
      "address": "$PRINTER_IP",
      "inputId": "Roll",
      "settings": {
        "mode": "color",
        "quality": "normal",
        "nesting": false,
        "gap": 2.5,
        "copies": 1,
        "alignment": "left",
        "margins": "printerMargins"
      }
    }
  ]
}
EOF

log "7/7 启动 HP Click 并核验"
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS open -a "/Applications/HP Click.app"
sleep 8
echo "默认打印机：$(lpstat -d 2>&1)"
echo "队列参数：$(lpoptions -p "$QUEUE" 2>&1 | tr ' ' '\n' | grep -E '^(device-uri|media)=' | tr '\n' ' ')"
echo ""
echo "全部完成。"
echo "若系统弹出本地网络/防火墙授权，请点「允许」。"
echo "若 HP Click 未显示设备，点「手动添加」并输入 $PRINTER_IP（老机型自动搜索发现不了属正常现象）。"
