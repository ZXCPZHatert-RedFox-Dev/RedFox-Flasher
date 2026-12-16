#!/usr/bin/env bash
set -e

REPO_KERNEL="ZXCPZHatert-RedFox-Dev/android_kernel_motorola_cuscoi"
REPO_REC="ZXCPZHatert-RedFox-Dev/RedFox-Recovery-cuscoi"
REPO_GSI="ZXCPZHatert-RedFox-Dev/RedFox-VoltageOS-A17-microG-GSI"
REPO_MOD="ZXCPZHatert-RedFox-Dev/RedFox-Moto-Tweaks"
WORK_DIR="$HOME/Motorola_Edge50Fusion_Ready/builds"
mkdir -p "$WORK_DIR/backups"

while true; do
  clear
  echo "======================================================="
  echo "   🦊 REDFOX-FLASHER (Motorola Edge 50 Fusion / cuscoi)"
  echo "======================================================="
  echo "1) 📱 Живая диагностика телефона по ADB (Ядро, Слот, KSU)"
  echo "2) 📥 Скачать свежие релизы с GitHub (Ядро + Recovery + Модуль)"
  echo "3) 💾 Сделать полный бэкап разделов (boot, vendor_boot, recovery, dtbo, vbmeta)"
  echo "4) 🔑 Получить OEM Unlock Data (для разблокировки загрузчика Moto)"
  echo "5) 🧪 Временно загрузить RedFox Recovery (fastboot boot recovery.img)"
  echo "6) ⚡ Прошить RedFox Recovery постоянно (fastboot flash recovery)"
  echo "7) 📦 Установить все APK (KernelSU Next, Shizuku, DSU) и закинуть ZIP-модули"
  echo "8) 🔄 Перезагрузить телефон (System / Bootloader / Recovery)"
  echo "0) Выход"
  echo "-------------------------------------------------------"
  read -rp "Выберите действие [0-8]: " CHOICE

  case "$CHOICE" in
    1)
      echo -e "\n--- Диагностика Motorola Edge 50 Fusion (cuscoi) ---"
      adb shell '
        echo "Модель: $(getprop ro.product.model) ($(getprop ro.product.device))"
echo "Активный слот: $(getprop ro.boot.slot_suffix)"
echo "Ядро: $(uname -r)"
echo "Загрузчик: verifiedbootstate=$(getprop ro.boot.verifiedbootstate)"
echo "Батарея: $(cat /sys/class/power_supply/battery/capacity)% ($(cat /sys/class/power_supply/battery/status))"
' || echo "Телефон не найден по ADB!"
read -rp "Нажмите Enter..."
;;
2)
echo -e "\n--- Скачивание актуальных сборок cuscoi в $WORK_DIR ---"
gh release download v1.0.0-beta1 --repo "$REPO_KERNEL" -D "$WORK_DIR" --clobber
gh release download v1.0.0-beta2 --repo "$REPO_REC" -D "$WORK_DIR" --clobber
gh release download --repo "$REPO_MOD" --pattern "*.zip" -D "$WORK_DIR" --clobber
ls -lh "$WORK_DIR"
read -rp "Готово! Нажмите Enter..."
;;
3)
TS=$(date +%Y%m%d_%H%M%S)
BDIR="$WORK_DIR/backups/$TS"
mkdir -p "$BDIR"
echo -e "\n--- Снятие дампов критичных разделов в $BDIR ---"
adb shell "su -c '
        SLOT=$(getprop ro.boot.slot_suffix)
        for part in boot vendor_boot recovery dtbo vbmeta; do
          dd if=/dev/block/bootdevice/by-name/${part}${SLOT} of=/sdcard/${part}_backup.img bs=4M
        done
      '"
      for part in boot vendor_boot recovery dtbo vbmeta; do
        adb pull "/sdcard/${part}_backup.img" "$BDIR/"
      done
      adb shell "rm -f /sdcard/*_backup.img"
      echo "Все 5 разделов сохранены в $BDIR"
      read -rp "Нажмите Enter..."
      ;;
    4)
      echo -e "\n--- Получение кода разблокировки загрузчика Motorola ---"
      echo "Переведите телефон в режим Bootloader (Громкость Вниз + Питание) и нажмите Enter..."
      read -r
      fastboot oem get_unlock_data
      echo "Скопируйте 5 строк выше (без (bootloader)) и вставьте на портале Motorola Bootloader Unlock."
      read -rp "Нажмите Enter..."
      ;;
    5)
      IMG="$WORK_DIR/recovery.img"
      [ ! -f "$IMG" ] && gh release download v1.0.0-beta2 --repo "$REPO_REC" -p "recovery.img" -D "$WORK_DIR" --clobber
      echo "Переведите телефон в Bootloader и нажмите Enter для безопасного теста (fastboot boot)..."
      read -r
      fastboot boot "$IMG"
      read -rp "Нажмите Enter..."
      ;;
    6)
      IMG="$WORK_DIR/recovery.img"
      [ ! -f "$IMG" ] && gh release download v1.0.0-beta2 --repo "$REPO_REC" -p "recovery.img" -D "$WORK_DIR" --clobber
      echo "ВНИМАНИЕ: Убедитесь, что fastboot boot прошёл успешно! Нажмите Enter для прошивки recovery..."
      read -r
      fastboot flash recovery "$IMG" && fastboot reboot recovery
      read -rp "Готово! Нажмите Enter..."
      ;;
    7)
      echo -e "\n--- Установка APK и копирование ZIP-архивов в /sdcard/Download ---"
      for apk in "$HOME/Motorola_Edge50Fusion_Ready/apks"/*.apk; do
        [ -f "$apk" ] && adb install -r "$apk"
      done
      for zipf in "$HOME/Motorola_Edge50Fusion_Ready/modules"/*.zip "$WORK_DIR"/*.zip; do
        [ -f "$zipf" ] && adb push "$zipf" /sdcard/Download/
      done
      read -rp "Все APK установлены, архивы скопированы в Download! Нажмите Enter..."
      ;;
    8)
      echo "1) System  2) Bootloader  3) Recovery"
      read -rp "Куда перезагрузить? [1-3]: " RMODE
      case "$RMODE" in
        1) adb reboot || fastboot reboot ;;
        2) adb reboot bootloader || fastboot reboot-bootloader ;;
        3) adb reboot recovery || fastboot reboot recovery ;;
      esac
      ;;
    0) exit 0 ;;
  esac
done
