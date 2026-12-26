# DemirFit — Native iOS + Apple Watch (watchOS) Kurulum Rehberi

Bu klasörde **SwiftUI + HealthKit + WatchConnectivity + Live Activities (Dynamic Island)** ile hazırlanmış tam native Apple projesi yer alır.

## Klasör Yapısı
- `DemirFitCore/`: Ortak veri modelleri, 24 alet / 34 hareket kataloğu (`Resources/*.json`), Epley 1RM & progresif yükleme motoru, plaka hesaplayıcı, ekipman eşleştirici ve haftalık kas hacmi motoru (Swift Package).
- `DemirFitApp/`: iPhone (iOS 17+) ana uygulaması — HealthKit, WatchConnectivity, Live Activities, alet rehberi ve antrenman ekranları.
- `DemirFitWatch/`: Apple Watch (watchOS 10/11+) tam bağımsız (iPhone dolaptayken çalışan) eşlikçi uygulaması:
  - **Canlı Sağlık & Modlar:** Kuvvet, **Berlika Havuz 25m** (otomatik `enableWaterLock()`), **Sauna / Hamam 12 dk** (155 BPM / 15 dk güvenlik uyarısı) ve Kardiyo Bölge 2.
  - **CoreMotion Otomatik Tekrar & Tempo:** 50 Hz bilek ivmeölçer verisinden tekrar sayımı, eksantrik/konsantrik sn ve hız kaybı yorgunluk uyarısı.
  - **Karvonen HRR & TRIMP:** Dinlenme nabız düşüşü toparlanma kontrolü ve 0–100 antrenman yükü skoru.
  - **WorkoutKit & AppIntents:** Berlika kardiyo interval planını Apple Antrenman uygulamasına aktarır; **Apple Watch Ultra Action Button**, **Siri** ve **watchOS 11 Double Tap** desteklidir.
  - **Always-On Display (AOD):** Düşük güç ekranı ve saatten **Alet Dolu?** alternatif seçimi.
- `DemirFitWatchWidgets/`: Smart Stack ve Saat Yüzü Complications (`accessoryCircular`, `accessoryRectangular`, `accessoryInline`, `accessoryCorner`).
- `DemirFitWidgets/`: Dynamic Island ve Kilit Ekranı geri sayım Live Activity widget'ı.
- `project.yml`: XcodeGen proje manifesti.

---

## Adım 1: Xcode ve XcodeGen Kurulumu (Bir Kez)
1. Mac App Store'dan ücretsiz **Xcode** uygulamasını kur ve bir kez açıp lisans onayını tamamla.
2. Terminal'de Xcode komut satırı yolunu seç ve `xcodegen` kur:
   ```bash
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   brew install xcodegen
   ```

## Adım 2: `DemirFit.xcodeproj` Üretme
```bash
cd /Users/muhsin/.gemini/antigravity/scratch/demirfit/apple
xcodegen generate
open DemirFit.xcodeproj
```

## Adım 3: Kendi iPhone ve Apple Watch'una Yükleme (Ücretsiz Apple ID ile)
1. Xcode'da sol üstten **DemirFit** projesini seç → her 3 target için (`DemirFitApp`, `DemirFitWatch`, `DemirFitWidgets`) **Signing & Capabilities** sekmesinde kendi Apple ID Team hesabını seç.
2. Bundle Identifier ve App Group (`group.com.muhsin.demirfit`) değerlerini kendi benzersiz önekinle güncelle (gerekirse).
3. iPhone'unu kabloyla bağla, iPhone'da **Ayarlar → Gizlilik ve Güvenlik → Geliştirici Modu**'nu aç.
4. Xcode üst çubuğundan `DemirFitApp` + kendi iPhone'unu seçip **Run (⌘R)** bas. Watch uygulaması eşleşmiş Apple Watch'una otomatik yüklenir (veya Watch hedefini seçip ayrıca çalıştırabilirsin).

> **Not:** Ücretsiz Apple ID ile yüklenen uygulamalar 7 günde bir Xcode'dan yeniden imzalanmalıdır. Yıllık Apple Developer hesabıyla 1 yıl boyunca kesintisiz çalışır.

## Adım 4: Ortak Kataloğu Güncelleme
`shared/data/*.json` dosyalarını düzenlersen hem web hem Apple tarafını senkronize etmek için:
```bash
bash /Users/muhsin/.gemini/antigravity/scratch/demirfit/scripts/sync_catalog_to_apple.sh
python3 /Users/muhsin/.gemini/antigravity/scratch/demirfit/scripts/validate_catalog.py
```

---

## Alternatif: Xcode Kurmadan Hemen iPhone'da Kullanma (Web PWA + Kestirmeler)
1. Bilgisayarda çalışan web adresini aynı Wi-Fi'daki iPhone'un Safari tarayıcısında aç.
2. **Paylaş → Ana Ekrana Ekle** diyerek tam ekran uygulama olarak kur.
3. Antrenman bitiminde **"Apple Sağlık / Kestirmeler JSON Kopyala"** butonuna basıp Apple **Kestirmeler (Shortcuts)** uygulamasında *"Log Workout"* aksiyonuyla Apple Sağlık'a aktarabilirsin.
