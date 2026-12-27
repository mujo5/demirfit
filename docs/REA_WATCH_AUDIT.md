# DemirFit v4 — REA Artifact Denetimi & Apple Watch Ultra Mimarisi

Tarih: 2026-12-27  
Kullanılan Araç: `rea@7.0.0`  
İncelenen Artifact: `/Users/muhsin/.gemini/antigravity/scratch/demirfit/web/dist`  
Kök SHA-256: `d4dbd806f358e6f11d101a7b1637b6126934dbdc069559297a1532ff8e4031ec`

---

## 1. REA Yayın Sızıntısı Denetimi (`audit-release-exposure`)
- **Evidence ID:** `ev_1990e4ef779ee2c52d17934f6495c59aeb9530a6e596c71a6bc93411d2fe1cb2`
- **Özet Durum:** `exposed: 0` · `not_observed: 2` · `unknown: 7` · `not_assessed: 1` · `no_exposure_observed_in_assessed_checks: true`
- **Gözlenen Yokluklar (`not_observed`):**
  - `packaging.extractable_payload` — gömülü/çıkarılabilir zararlı veya gereksiz paket yok.
  - `native.debug_companions` — kardeş `.pdb`, `.dSYM`, `.debug` veya `.map` dosyası yok.
- **Not (Sınırlar):** `unknown` olarak kalan `electron.*` ve `text.credential_markers` kontrolleri bu statik tarayıcı profilinde uygulanabilir değil veya doğrulanmadı; bu rapor uygulamanın mutlak güvenli olduğunu iddia etmez, yalnızca incelenen `dist/` paketinde açık sızıntı gözlemlenmediğini belgeler.

## 2. REA JavaScript Uygulama Grafiği (`analyze-javascript-application`)
- **Evidence ID:** `ev_a85e93c12516bceb49f306f7b79d7e55e288130fc12e0dd20e9bcac37f3101f0`
- **Kapsam & İstatistikler:**
  - İlgili dosya: **4** (`index.html`, `manifest.json`, `sw.js`, `assets/index-*.js`)
  - Okunan toplam metin: **580.375 byte** (`invalid_utf8_files: 0`)
  - Parse edilen JS dosyası: **2** (`skipped_javascript_files: 0`, `parse_failures: 0`)
  - Ziyaret edilen AST düğümü: **118.668**
  - Bulgu sayısı: **5** (Electron IPC/preload sınırı yok: tüm sayaçlar 0)

## 3. Gerçek Bir `.ipa` / Watch Uygulaması veya Binary Analizi İçin REA Komutları
Makinede şu an üçüncü taraf fitness `.app` veya `.ipa` paketi bulunmuyor. Kendi edindiğin veya Xcode ile derlediğin bir `.ipa` / `.app` paketini REA ile denetlemek için:

```bash
# 1. Yayın sızıntısı ve debug companion kontrolü
rea audit-release-exposure /mutlak/yol/Uygulama.app --json

# 2. Bundle plist / Interface Builder / asset catalog incelemesi
rea decode-interface-builder /mutlak/yol/Uygulama.app --json

# 3. Mach-O hardening ve Swift sembol incelemesi
rea inspect-binary-hardening /mutlak/yol/Uygulama.app/Uygulama --json
rea demangle-swift <sembol_adi>
```

## 4. DemirFit v4 Apple Watch Ultra Mimarisi (Gözlemlenen Kod Yapısı)
- `DemirFitCore/Engines/RepCadenceAnalyzer.swift`: 50 Hz `CoreMotion` düşük geçiren filtre (`alpha = 0.22`) + histerezis durum makinesi ile otomatik tekrar sayımı, eksantrik/konsantrik tempo ve hız kaybı (`%20+`) yorgunluk uyarısı.
- `DemirFitCore/Engines/WatchBiometricsEngine.swift`: Karvonen 5 nabız bölgesi, dinlenme nabız düşüşü (HRR), TRIMP tabanlı 0–100 yük skoru ve Berlika Sauna/Hamam 155 BPM / 15 dk güvenlik kontrolü.
- `DemirFitWatch/Services/WatchStandaloneStore.swift`: iPhone dolaptayken Watch üzerinde tam Berlika antrenmanı, *Alet Dolu?* alternatif seçimi ve `transferUserInfo` güvenilir senkron kuyruğu.
- `DemirFitWatch/Services/WorkoutKitExporter.swift`: Berlika Bölge 2 / interval koşu bandı ve bisiklet planını doğrudan Apple Antrenman uygulamasına aktarır.
- `DemirFitWatch/Intents/DemirFitWatchIntents.swift`: Siri ve Apple Watch Ultra Action Button kısayolları.
- `DemirFitWatchWidgets/DemirFitWatchWidgets.swift`: Smart Stack ve 4 saat yüzü complication ailesi.
- **Doğrulama:** `DemirFitCore` `swift build` + `verify_core_v4` (`reps=7 ecc=1.4s conc=1.3s loss=25.6%`) **PASS**; 4 Apple target'ı (`DemirFitApp`, `DemirFitWatch`, `DemirFitWatchWidgets`, `DemirFitWidgets`) için `swiftc -parse` **0 hata**.

---

## 5. DemirFit v6 — Flagship Fitness OS REA Artifact Denetimi

Tarih: 2026-12-27  
Kullanılan Araç: `rea@7.0.0`  
İncelenen Artifact: `/Users/muhsin/.gemini/antigravity/scratch/demirfit/web/dist`  
Kök SHA-256: `8ec889ac2f8f0113b17f707556e8a3791a78b6980660695861fd707cad4286e3`

### 5.1 Yayın Sızıntısı Denetimi (`audit-release-exposure`)
- **Evidence ID:** `ev_e132dd13075d0fe5fe4c105883eb50274d59a48e808d25fe42b468c10d1ff6a1`
- **Özet Durum:** `exposed: 0` · `not_observed: 2` · `unknown: 7` · `not_assessed: 1` · `no_exposure_observed_in_assessed_checks: true`
- **Gözlenen Yokluklar (`not_observed`):** `packaging.extractable_payload`, `native.debug_companions`.
- **Sınırlar (`unknown` / `not_assessed`):** `javascript.source_map_sources`, `javascript.source_maps`, `electron.*`, `text.credential_markers` kontrolleri `unknown`; `android.manifest` kontrolü `not_assessed`. Bu rapor mutlak güvenlik iddiası taşımaz; yalnızca değerlendirilen kontrollerde sızıntı gözlemlenmediğini belgeler.

### 5.2 JavaScript Uygulama Grafiği (`analyze-javascript-application`)
- **Parent Evidence ID:** `ev_dedd150aa49cc08639f9d8e6a5e0a9ee80b7aa0c13f978fe3d50060e58307a96`
- **Summary Evidence ID:** `ev_1197f01a7ea2d176ad8157d3e0b39797ca00798d5ab1adc4579f91a82995c480`
- **Kapsam & İstatistikler:**
  - İlgili dosya: **13** (`index.html`, `sw.js`, 11 JS parçası)
  - Okunan toplam metin: **634.143 byte** (`invalid_utf8_files: 0`)
  - Parse edilen JS dosyası: **11** (`skipped_javascript_files: 0`, `parse_failures: 0`)
  - Ziyaret edilen AST düğümü: **124.950**
  - Bulgu sayısı: **326** (`application_unknowns: 0`, Electron IPC/preload sayaçlarının tamamı `0`)
  - Semantik kapsam: `partial` (dosya başına `max_semantic_nodes_per_file: 20000` ve `alias_selections: 512` sınırları nedeniyle `semantic_unknowns: 27715`, 3 kaynakta `examination: limited`).

### 5.3 Code-Splitting Özeti (0 >500 kB Vite Uyarısı)
v4'te tek büyük JS paketi yerine v6'da `manualChunks` + `React.lazy` ile parçalı mimariye geçildi:
- `assets/index-rgJe226b.js`: 321K (`328.89 kB` ham)
- `assets/catalog-data-C181Ak46.js`: 153K
- `assets/GymAnalyzerView-PwUovTVT.js`: 38K
- `assets/vendor-icons-icpmVu57.js`: 34K
- `assets/EquipmentLibraryView-B7NG_2yD.js`: 17K
- `assets/BodyNutritionView-BhW1YYZJ.js`: 16K
- `assets/WatchCompanionModal-D_LjmUKF.js`: 15K
- `assets/ProgressView-Do5LOR_u.js`: 10K
- `assets/MuscleMapSVG-BynGsYYq.js`: 8.9K
- `assets/vendor-react-eY0G_3bL.js`: 4.1K

### 5.4 v6 Flagship Doğrulama Özeti
- **Katalog:** `30` ekipman (`30/30` kullanılıyor), `52` hareket (`17/17` birincil kas kapsanıyor), `0` hata.
- **Web Test & Build:** Vitest **9/9 PASS**; `VITE_BASE_PATH=/demirfit/ npm run build` **0 hata, 0 >500 kB uyarısı**.
- **Native Apple (Swift 6.1.2 CLT):** `DemirFitCore` `swift build` (`3.24s`), `verify_core_v6` (`ALL DEMIRFITCORE V6 FLAGSHIP ASSERTIONS PASSED!`), 4 target (`DemirFitApp`, `DemirFitWatch`, `DemirFitWatchWidgets`, `DemirFitWidgets`) için `swiftc -parse` **0 hata**.
- **Apple Watch SE Notu:** v5'te eklenen `WatchDeviceProfile`, `WatchVoiceCoach`, 3 yönlü Digital Crown değiştirici, gerçek `distanceSwimming` 25m tur sayacı, yerel `UserDefaults` ağırlık hafızası ve sauna ısı/conta uyarıları korunmuş; `WatchHomeView.swift` üzerine kayıtlı ağırlık sayısı rozeti eklenmiştir.

---

## 6. DemirFit v7 — Ultimate Flagship REA Artifact Denetimi

Tarih: 2026-12-27  
Kullanılan Araç: `rea@7.0.0`  
İncelenen Artifact: `/Users/muhsin/.gemini/antigravity/scratch/demirfit/web/dist`  
Kök SHA-256: `f4b9b110feb01f9192134d4b18afc79bfcda3a491ed6d123ce5b0a34c6f6197f`

### 6.1 Yayın Sızıntısı Denetimi (`audit-release-exposure`)
- **Evidence ID:** `ev_b3b2683b3f64b826213a83fd6f37726bb32b070ae6d8c58b57364b69b08aef40`
- **Özet Durum:** `exposed: 0` · `not_observed: 2` · `unknown: 7` · `not_assessed: 1` · `no_exposure_observed_in_assessed_checks: true`
- **Sınırlar:** `unknown` ve `not_assessed` kontroller nedeniyle mutlak güvenlik iddiası taşımaz; yalnızca değerlendirilen kontrollerde sızıntı gözlenmediğini belgeler.

### 6.2 JavaScript Uygulama Grafiği (`analyze-javascript-application`)
- **Parent Evidence ID:** `ev_536d58901e0d81552905d9899ddc113e5c07782d0371b98b5e3bbac85e3016f0`
- **Summary Evidence ID:** `ev_b820b313c2c8bc9a66d2da6532ca3af2904f1ae0454af70bc287889a3fb1e979`
- **Kapsam & İstatistikler:**
  - İlgili dosya: **14** (`index.html`, `manifest.json`, `sw.js`, 11 JS parçası)
  - Okunan toplam metin: **656.469 byte** (`invalid_utf8_files: 0`)
  - Parse edilen JS dosyası: **12** (`skipped_javascript_files: 0`, `parse_failures: 0`)
  - Ziyaret edilen AST düğümü: **129.547**
  - Bulgu sayısı: **357** (`application_unknowns: 0`, Electron IPC/preload sayaçlarının tamamı `0`)
  - Semantik kapsam: `partial` (`semantic_unknowns: 29740`)

### 6.3 Code-Splitting Özeti (0 >500 kB Vite Uyarısı)
- `assets/index-DFfAPLWA.js`: `335.42 kB` (`98.77 kB` gzip)
- `assets/catalog-data-C181Ak46.js`: `156.57 kB`
- `assets/GymAnalyzerView-B-F82719.js`: `38.80 kB`
- `assets/vendor-icons-WaU1FJ2A.js`: `35.95 kB`
- `assets/EquipmentLibraryView-CFbfkCr3.js`: `18.77 kB`
- `assets/BodyNutritionView-B66K9_Mt.js`: `18.72 kB`
- `assets/ProgressView-CqKkNryZ.js`: `17.08 kB`
- `assets/WatchCompanionModal-Dd-1-Y8_.js`: `15.24 kB`
- `assets/MuscleMapSVG-D9IS8M1Y.js`: `9.14 kB`
- `assets/vendor-react-fSyoPS5c.js`: `4.22 kB`
- `assets/analytics-DR94hDYJ.js`: `3.38 kB`

### 6.4 v7 Doğrulama Özeti
- **Katalog:** `30` ekipman (`30/30`), `52` hareket (`17/17` kas), `0` hata.
- **Web Test & Build:** Vitest **15/15 PASS**; `tsc --noEmit` ve `VITE_BASE_PATH=/demirfit/ npm run build` **0 hata, 0 >500 kB uyarısı**.
- **Native Apple (Swift 6.1.2 CLT):** `DemirFitCore` `swift build` (`3.80s`), `verify_core_v7` (`ALL DEMIRFITCORE V7 FLAGSHIP ASSERTIONS PASSED!`), 4 target (`DemirFitApp`, `DemirFitWatch`, `DemirFitWatchWidgets`, `DemirFitWidgets`) için `swiftc -parse` **0 hata**.
- **Yeni v7 Yetenekleri:** Özel egzersiz uçtan uca entegrasyonu (düzenle/sil/hacim/toparlanma), kalıcı kişisel makine ayar notları (`exerciseNotes` + Watch SE `UserDefaults`), otomatik Deload ölçekleme (Web + Watch), Push/Pull ve Quad/Arka Bacak kas dengesi, 28 günlük aktivite ısı takvimi, seans tonaj trendi, 7 günlük ağırlık hareketli ortalaması, haftalık beslenme uyumu, hareket sıralama/çıkarma, tek tıkla önceki set doldurma, PWA `demirfit-pwa-v7` offline sertleştirme ve iOS Ana Ekrana Ekle rehberi.

---

## 7. DemirFit v8 — Apple Watch SE Pro Edition REA Denetimi

Tarih: 2026-12-27  
Kullanılan Araç: `rea@7.0.0`  
İncelenen Artifact: `/Users/muhsin/.gemini/antigravity/scratch/demirfit/web/dist`  
Kök SHA-256: `86f23197a6f02d0081509663de374275d0efe64642f4c5d9d208649f265346c9`

### 7.1 Yayın Sızıntısı Denetimi (`audit-release-exposure`)
- **Evidence ID:** `ev_3340f91e949b60956c8ea9040ec5b86cafc160b9db2c6a021ea696eee777dc6e`
- **Özet Durum:** `exposed: 0` · `not_observed: 2` · `unknown: 7` · `not_assessed: 1` · `no_exposure_observed_in_assessed_checks: true`
- **Sınırlar:** `unknown` / `not_assessed` kontroller nedeniyle mutlak güvenlik iddiası taşımaz; yalnızca değerlendirilen kontrollerde sızıntı gözlenmediğini belgeler.

### 7.2 JavaScript Uygulama Grafiği (`analyze-javascript-application`)
- **Parent Evidence ID:** `ev_7a93e2e5744aca0ffbb0c5335c582f5c05ce9cd9d11a4bc63e8c3f414d394104`
- **Summary Evidence ID:** `ev_9c9cc7d6dd4cf7e1e8d20cf00a39f90186a2ee231334703217506056d6d8d90d`
- **Kapsam & İstatistikler:**
  - İlgili dosya: **14**, parse edilen JS: **12** (`parse_failures: 0`, `skipped_javascript_files: 0`, `invalid_utf8_files: 0`)
  - Okunan metin: **666.852 byte**, ziyaret edilen AST düğümü: **131.561**, bulgu: **366**
  - Electron IPC/preload sayaçları: tamamı `0`; `application_unknowns: 0`; semantik kapsam: `partial` (`semantic_unknowns: 30388`)

### 7.3 Code-Splitting Özeti (0 >500 kB Vite Uyarısı)
- `assets/index-CZc1b-mN.js`: `341.22 kB` (`100.49 kB` gzip)
- `assets/catalog-data-C181Ak46.js`: `156.57 kB`
- `assets/GymAnalyzerView-CET0IOPv.js`: `38.80 kB`
- `assets/vendor-icons-WaU1FJ2A.js`: `35.95 kB`
- `assets/WatchCompanionModal-Dkb7PBQF.js`: `19.82 kB`
- `assets/EquipmentLibraryView--MJ66PnT.js`: `18.77 kB`
- `assets/BodyNutritionView-BcZ0a95j.js`: `18.72 kB`
- `assets/ProgressView-Z3Pa5L1g.js`: `17.08 kB`
- `assets/MuscleMapSVG-kt7LL94c.js`: `9.14 kB`
- `assets/vendor-react-fSyoPS5c.js`: `4.22 kB`
- `assets/analytics-C8pZtFDL.js`: `3.38 kB`

### 7.4 v8 Doğrulama Özeti
- **Katalog:** `30` ekipman (`30/30`), `52` hareket (`17/17` kas), `0` hata.
- **Web Test & Build:** Vitest **19/19 PASS**; `tsc --noEmit` ve `VITE_BASE_PATH=/demirfit/ npm run build` **0 hata, 0 >500 kB uyarısı**.
- **Native Apple (Swift 6.1.2 CLT):** `DemirFitCore` `swift build` (`0.73s`), `verify_core_v8` (`ALL DEMIRFITCORE V8 WATCH SE PRO ASSERTIONS PASSED!`), 4 Apple target parse **0 hata**.
- **Yeni Watch SE Pro Yetenekleri:** HRV (SDNN) + Dinlenme Nabzı + Uyku tabanlı **Sabah Hazırlık Skoru**, 4 profilli **CoreMotion Sensör Kalibrasyonu** (`Dikey İtiş / Yatay Çekiş / Curl Yayı / Alt Vücut`), göz temassız **3-1-1 Haptic Tempo Metronomu**, **Bölge 2 Kardiyo Nabız Kilidi**, **25m Havuz SWOLF** skoru, **SE Pil Bütçesi**, App Group tabanlı canlı **Watch Complication Snapshot** ve 2 yeni Siri/AssistiveTouch intent'i (`LogWaterIntent`, `CheckReadinessIntent`).

---

## 8. DemirFit v9 — Sağlık, Tansiyon Günlüğü & Kardiyo Güvenlik REA Denetimi

Tarih: 2026-12-27  
Kullanılan Araç: `rea@7.0.0`  
İncelenen Artifact: `/Users/muhsin/.gemini/antigravity/scratch/demirfit/web/dist`  
Kök SHA-256: `9360c5fbb844df23d3f0930aad76b760ecb5d216a5dbdcb0d62b926538e5bfc8`

### 8.1 Yayın Sızıntısı Denetimi (`audit-release-exposure`)
- **Evidence ID:** `ev_dde411fd0ca0d7639c3c4ff2bcbfd0218c9514d03fe8b6524248fa43e76c9d7e`
- **Özet Durum:** `exposed: 0` · `not_observed: 2` · `unknown: 7` · `not_assessed: 1` · `no_exposure_observed_in_assessed_checks: true`
- **Sınırlar:** `unknown` / `not_assessed` kontroller nedeniyle mutlak güvenlik iddiası taşımaz; yalnızca değerlendirilen kontrollerde sızıntı gözlenmediğini belgeler.

### 8.2 JavaScript Uygulama Grafiği (`analyze-javascript-application`)
- **Parent Evidence ID:** `ev_36b3eba5fb9567e7b8186d2ff9b52b06edd848cd0154bbd5b7978e404c9141e2`
- **Summary Evidence ID:** `ev_cc50f9fc4f8e942c160ca81fc83bb1b42881bbd27073c0924e7bcbafc730b7ab`
- **Kapsam & İstatistikler:**
  - İlgili dosya: **14**, parse edilen JS: **12** (`parse_failures: 0`, `skipped_javascript_files: 0`, `invalid_utf8_files: 0`)
  - Okunan metin: **682.212 byte**, ziyaret edilen AST düğümü: **134.362**, bulgu: **382**
  - Electron IPC/preload sayaçları: tamamı `0`; `application_unknowns: 0`; semantik kapsam: `partial` (`semantic_unknowns: 31400`)

### 8.3 v9 Doğrulama Özeti
- **Katalog:** `30` ekipman (`30/30`), `52` hareket (`17/17` birincil kas), `0` hata.
- **Web Test & Build:** Vitest **24/24 PASS**; `tsc --noEmit` ve `VITE_BASE_PATH=/demirfit/ npm run build` **0 hata, 0 >500 kB uyarısı** (`index-3PW2tRep.js` `346.31 kB` / `102.41 kB` gzip).
- **Native Apple (Swift 6.1.2 CLT):** `DemirFitCore` `swift build` (`1.07s`), `verify_core_v9` (`ALL DEMIRFITCORE V9 HEALTH SAFETY ASSERTIONS PASSED!`), 4 target parse **0 hata**.
- **Yeni v9 Sağlık Yetenekleri:** Üst kol manşonlu tansiyon günlüğü + Valsalva/Bölge 2 egzersiz güvenlik uyumu, `HealthKit` `HKCorrelation` `.bloodPressure` & `.vo2Max` senkronu, VO₂max/HRR-1dk kardiyo sağlık paneli, HRV/RHR/uyku sapması erken uyarı bayrağı, göz kapalı 2 dk 4-4-6 soğuma nefesi (Web + Watch SE Taptic Engine), antrenman+sauna hidrasyon tahmini ve `demirfit-pwa-v9`.

---

## 9. DemirFit v10 — iPhone USB Hazırlık, Xcode Düzeltmeleri & Paylaşım REA Denetimi

Tarih: 2026-12-27  
Kullanılan Araç: `rea@7.0.0`  
İncelenen Artifact: `/Users/muhsin/.gemini/antigravity/scratch/demirfit/web/dist`  
Kök SHA-256: `4e638570ac3ae10f1659d46366d7ec92fd2853a85954248ac9eb930926cf2a04`

### 9.1 Yayın Sızıntısı Denetimi (`audit-release-exposure`)
- **Evidence ID:** `ev_0413ce3248830ce4b196c98077b55bfcce3574c7dd9859950591ba62201c49bb`
- **Özet Durum:** `exposed: 0` · `not_observed: 2` · `unknown: 7` · `not_assessed: 1` · `no_exposure_observed_in_assessed_checks: true`
- **Sınırlar:** `unknown` / `not_assessed` kontroller nedeniyle mutlak güvenlik iddiası taşımaz; yalnızca değerlendirilen kontrollerde sızıntı gözlenmediğini belgeler.

### 9.2 JavaScript Uygulama Grafiği (`analyze-javascript-application`)
- **Parent Evidence ID:** `ev_df507006096cc4bcb444397cf5889fd307eab4a44284c443c1a4b05f03f6f77b`
- **Summary Evidence ID:** `ev_0dae06e68c7a8e7004d317703b20ff46aa9f6624c92d6cc158be7b62a58b788c`
- **Kapsam & İstatistikler:**
  - İlgili dosya: **14**, parse edilen JS: **12** (`parse_failures: 0`, `skipped_javascript_files: 0`, `invalid_utf8_files: 0`)
  - Okunan metin: **690.276 byte**, ziyaret edilen AST düğümü: **135.994**, bulgu: **388**
  - Electron IPC/preload sayaçları: tamamı `0`; `application_unknowns: 0`; semantik kapsam: `partial` (`semantic_unknowns: 31863`)

### 9.3 v10 Doğrulama Özeti
- **Xcode / Cihaz Düzeltmeleri:** `WatchComplicationSnapshot.appGroupId` tüm `.entitlements` dosyalarıyla eşleşecek şekilde `group.com.muhsin.demirfit` olarak düzeltildi; `project.yml` içine `DemirFitWatchWidgets` → `DemirFitCore` bağımlılığı eklendi; `Info.plist` HealthKit açıklamaları v9 tiplerini kapsayacak şekilde güncellendi; `scripts/deploy_to_iphone.sh` (`bash -n` OK) eklendi; `apple/README_XCODE.md` v10'a güncellendi.
- **Web Test & Build:** Vitest **26/26 PASS**; `tsc --noEmit` ve `VITE_BASE_PATH=/demirfit/ npm run build` **0 hata, 0 >500 kB uyarısı** (`index-DdxPJ-fW.js` `352.01 kB` / `104.15 kB` gzip).
- **Native Apple (Swift 6.1.2 CLT):** `DemirFitCore` `swift build` (`0.56s`), `verify_core_v10` (`ALL DEMIRFITCORE V10 ASSERTIONS PASSED!`), 4 target parse **0 hata**.
- **Yeni v10 Özellikleri:** UTF-8 base64url `?importProgram=` program paylaşım/içe aktarma linki, bitiş ekranında tek-tık akıllı hidrasyon ekleme, Dashboard'da `+45d Reformer` ve canlı **4 Dk HIIT Tabata (20s/10s × 8)** zamanlayıcısı, `GymAnalyzerView` içinde **iPhone USB & Watch SE Kurulum Merkezi** ve `demirfit-pwa-v10`.
