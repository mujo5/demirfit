#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APPLE_DIR="$ROOT_DIR/apple"

echo "==> [1/5] Ortak katalog doğrulanıyor ve Apple paketine senkronize ediliyor..."
python3 "$ROOT_DIR/scripts/validate_catalog.py"
bash "$ROOT_DIR/scripts/sync_catalog_to_apple.sh"

echo "==> [2/5] Xcode kurulumu kontrol ediliyor..."
if [ ! -d "/Applications/Xcode.app" ]; then
  echo ""
  echo "HATA: /Applications/Xcode.app bulunamadı."
  echo "Gerçek iPhone ve Apple Watch SE'ye USB'den yüklemek için:"
  echo "  1) Mac App Store'dan ücretsiz 'Xcode' uygulamasını indir ve bir kez açıp lisans onayını tamamla."
  echo "  2) Terminalde çalıştır:"
  echo "     sudo xcode-select -s /Applications/Xcode.app/Contents/Developer"
  echo "  3) Ardından bu script'i tekrar çalıştır:"
  echo "     bash \"$ROOT_DIR/scripts/deploy_to_iphone.sh\""
  exit 1
fi

echo "==> [3/5] XcodeGen kontrol ediliyor..."
if ! command -v xcodegen >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    echo "xcodegen bulunamadı, Homebrew ile kuruluyor..."
    brew install xcodegen
  else
    echo "HATA: xcodegen ve Homebrew bulunamadı. Önce 'brew install xcodegen' kurun."
    exit 1
  fi
fi

echo "==> [4/5] DemirFit.xcodeproj üretiliyor..."
cd "$APPLE_DIR"
xcodegen generate

echo "==> [5/5] USB'den bağlı cihazlar listeleniyor..."
if xcrun devicectl list devices >/dev/null 2>&1; then
  xcrun devicectl list devices || true
else
  echo "(devicectl çıktısı alınamadı — iPhone'u USB ile bağlayıp 'Bu Bilgisayara Güven' onayını verin.)"
fi

echo ""
echo "Hazır! Xcode açılıyor..."
echo "Xcode içinde her 4 target (DemirFitApp, DemirFitWatch, DemirFitWatchWidgets, DemirFitWidgets)"
echo "için 'Signing & Capabilities' sekmesinden kendi Apple ID Team hesabınızı seçin."
echo "Ardından iPhone'da Ayarlar > Gizlilik ve Güvenlik > Geliştirici Modu'nu açıp Run (Cmd+R) basın."
open "$APPLE_DIR/DemirFit.xcodeproj"
