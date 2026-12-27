# DemirFit — Native iOS + Apple Watch SE/Ultra Kurulum Rehberi (v10)

Bu klasörde **SwiftUI + HealthKit + WatchConnectivity + WidgetKit / Dynamic Island + CoreMotion** ile hazırlanmış tam native Apple projesi yer alır.

## Klasör Yapısı
- `DemirFitCore/`: Ortak veri modelleri, **30 alet / 52 hareket** kataloğu (`Resources/*.json`, 17/17 birincil kas), Epley 1RM & progresif yükleme, plaka hesaplayıcı, ekipman eşleştirici, haftalık kas hacmi, kas toparlanma (`MuscleRecoveryEngine`), mezösiklus/deload (`MesocycleEngine`), kas dengesi & tonaj/trend analitiği (`TrainingAnalyticsEngine`), Watch SE sabah hazırlık & Bölge 2 & pil bütçesi (`SEReadinessEngine`), tansiyon/VO₂max/HRR/4-4-6 nefes güvenlik motoru (`HealthSafetyEngine`) ve App Group complication köprüsü (`WatchComplicationSnapshot`).
- `DemirFitApp/`: iPhone (iOS 17+) ana uygulaması — HealthKit (nabız, HRV, dinlenme nabzı, uyku, VO₂max, HRR-1dk, manşonlu tansiyon `HKCorrelation`), WatchConnectivity, Live Activities, alet rehberi ve antrenman ekranları.
- `DemirFitWatch/`: Apple Watch SE & Ultra (watchOS 10/11+) tam bağımsız eşlikçi uygulaması:
  - **Modlar:** Kuvvet, **Bölge 2 Kardiyo Nabız Kilidi**, **Berlika Havuz 25m** (otomatik `enableWaterLock()`, gerçek `distanceSwimming` + `SWOLF`), **Sauna / Hamam 12 dk** (SE ısı/conta ve 155 BPM güvenlik uyarısı), **Soğuma Nefesi (2 dk 4-4-6 Taptic Engine)**.
  - **Apple Watch SE Pro:** `WatchVoiceCoach` (AirPods Türkçe sesli anons), **3 yönlü Digital Crown** (`Kg ↔ Tekrar ↔ RPE`), **3-1-1 Haptic Tempo Metronomu**, **4 profilli 50 Hz CoreMotion** sensör kalibrasyonu (`Dikey İtiş / Yatay Çekiş / Curl Yayı / Alt Vücut`), dinlenmede sensör uyku modu ile pil tasarrufu, yerel `UserDefaults` ağırlık + makine notu hafızası ve 6 Siri/AssistiveTouch intent'i.
- `DemirFitWatchWidgets/`: Smart Stack ve 4 saat yüzü complication ailesi (`WatchComplicationSnapshot`, App Group: `group.com.muhsin.demirfit`).
- `DemirFitWidgets/`: Dynamic Island ve Kilit Ekranı geri sayım Live Activity widget'ı.
- `project.yml`: XcodeGen proje manifesti (4 target eksiksiz bağlıdır).

---

## Tek Komutla iPhone & Apple Watch SE'ye Yükleme (Önerilen)
1. Mac App Store'dan ücretsiz **Xcode** uygulamasını kurup bir kez açın.
2. Terminalde:
   ```bash
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   bash /Users/muhsin/.gemini/antigravity/scratch/demirfit/scripts/deploy_to_iphone.sh
   ```
3. Script; katalog doğrulama + senkronizasyon + `xcodegen generate` + bağlı USB cihaz listesi + Xcode açılışını tek adımda yapar.
4. Xcode'da sol üstten **DemirFit** projesini seçip **her 4 target** (`DemirFitApp`, `DemirFitWatch`, `DemirFitWatchWidgets`, `DemirFitWidgets`) için **Signing & Capabilities** sekmesinde kendi Apple ID Team hesabınızı seçin.
5. iPhone'u USB ile bağlayın, **Ayarlar → Gizlilik ve Güvenlik → Geliştirici Modu**'nu açıp **Run (`⌘R`)** basın. Watch uygulaması eşli Apple Watch SE'nize otomatik yüklenir.

> **Not:** Ücretsiz Apple ID ile yüklenen uygulamalar 7 günde bir Xcode'dan yeniden imzalanır. Yıllık Apple Developer hesabında 1 yıl kesintisiz çalışır.

## Ortak Kataloğu Güncelleme
`shared/data/*.json` dosyalarını düzenlerseniz:
```bash
bash /Users/muhsin/.gemini/antigravity/scratch/demirfit/scripts/sync_catalog_to_apple.sh
python3 /Users/muhsin/.gemini/antigravity/scratch/demirfit/scripts/validate_catalog.py
```

## Xcode Kurmadan Hemen Kullanma (Canlı HTTPS PWA)
- iPhone Safari'den **https://mujo5.github.io/demirfit/** açıp **Paylaş → Ana Ekrana Ekle** yapın.
- Çevrimdışı önbellek (`sw.js`), sesli koç, Apple Takvim `.ics`, CSV, PNG paylaşım kartı ve Apple Sağlık Kestirmeler köprüsü anında çalışır.
