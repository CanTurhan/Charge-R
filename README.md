# Charge‑R

Elektrikli araç için koşullara göre tahmini menzil, yol rotası, şarj istasyonları
ve yakındaki mekânlar. Flutter uygulaması; geliştirme sürümü `1.0.0+3`.

## Kapsam

- Profile kaydedilen araç, model yılı ve kilometre ile yolculuk hesabı.
- Başlangıç bataryası, hız, sıcaklık, sürüş modu, klima yoğunluğu ve varış rezervi.
- Gerçek yol geometrisi ve şarj sapmaları üzerinden her yol bölümünün kontrolü.
  Yol sağlayıcısı çalışmazsa kuş uçuşu mesafe ile başarılı sonuç üretilmez.
- Şarj istasyonunun yaklaşık 1 km çevresinde restoran, fast food, kahve ve AVM.
  Haritayı sürüklemek yeni bölgeyi sorgular; kategori düğmeleri mevcut sonuçları filtreler.
  Yakınlık, yaya erişimi garantisi değildir.
- E‑posta/parola üyeliği, doğrulama, özel araç profili eşitleme ve hesap silme.
- Doğrulanmış üyeler için mekân/istasyon başına bir yorum ve 1–5 yıldız puan.
  Düzenleme/silme, şikâyet, kullanıcı engelleme ve destek iletişimi.
- Türkçe/İngilizce küfür ve hakaret sözlüğü hem uygulamada hem Firestore
  kurallarında kontrol edilir. Reddedilen metin yayınlanmaz. Türkçe uyarı:
  “Küfür veya hakaret içeren bir yorum girdiniz. Lütfen yorumunuzu kontrol edip tekrar paylaşın.”

Menzil bir tahmindir. Yükselti, trafik, değişen hava, gerçek batarya durumu ve
canlı istasyon müsaitliği model tarafından doğrulanmaz. Plan, en hızlı rota veya
araçla uyumlu/müsait şarj cihazı garantisi vermez. Dört sekme, renkler ve varlıklar korunur.

## Yapılandırma ve çalıştırma

Flutter 3.44.2 / Dart 3.12.2; iOS 15.0 ve üzeri.
Eski SwiftPM Firebase hedefi ile CocoaPods'un aynı sembolleri bağlamaması için
bu projede geçici olarak yalnızca CocoaPods kullanılır. Global Flutter ayarı değiştirilmez.
Bkz. [Flutter proje ayarı](https://docs.flutter.dev/tools/pubspec#enable-swift-package-manager-field).

1. `flutter pub get --offline` (paketler önbellekte yoksa normal `flutter pub get`).
2. `config/services.example.json` dosyasını `config/services.local.json` olarak kopyalayın.
3. Yalnızca Charge‑R için oluşturulan Geoapify Free anahtarını bu dosyaya yazın.
4. `flutter run --dart-define-from-file=config/services.local.json`

Yerel anahtar dosyaları Git tarafından yok sayılır. Anahtar kaynak koduna veya
dokümana eklenmez. Mobil uygulamaya gömülen sağlayıcı anahtarı sunucu sırrı değildir;
sağlayıcının izin verdiği API ve kota kısıtlarını kullanın. Geoapify anahtarı
2026-12-10 tarihinde yenilendi ve adres/rota/mekân canlı kontrolünden geçti.

`CHARGER_BACKEND_ENABLED` varsayılan olarak `false` kalır. Hesaplar ve canlı
yorumlar, gerçek Firebase planı ve güvenlik kuralları doğrulandıktan sonra açılmalıdır.
Kapalıyken yerel araç profili/menzil kullanılabilir; canlı üyelik veya yorum yayını sunulmaz.

## Ücretsiz servisler

2026‑12‑09 tarihinde doğrulanan sağlayıcı bilgileri:

| İşlev | Sağlayıcı | Yaklaşım |
| --- | --- | --- |
| Adres, yol rotası, mekân | Geoapify Free | 3.000 kredi/gün, 5 istek/s; kart gerektirmez. |
| Şarj istasyonları | OpenChargeMap | Mevcut Charge‑R anahtarı, sınırlı çevre sorguları. |
| Harita tabanı | OpenStreetMap standart döşemeleri | Görünür atıf, uygulama kimliği ve flutter_map HTTP önbelleği; toplu/offline indirme yok. |
| Üyelik, özel profil, yorumlar | Firebase Spark | 2026-12-09 tarihli salt okunur kontrolde faturalandırma kapalı, Firestore `eur3` ve e-posta/parola oturumu açık görüldü. |

1.000 kayıtlı kullanıcı ücretsiz kota garantisi oluşturmaz; günlük kullanım ve
sorgu sayısı belirleyicidir. Mekân sorguları en fazla 20 sonuç, 6 saat önbellek ve
eşzamanlı istek birleştirme kullanır. Harita hareketleri 1,4 saniye bekletilir;
500 m üzeri hareket yeni bölgeyi yükler. Kategori değişimi ek istek göndermez.
Yol, adres ve istasyon sorguları da sınırlı önbellek kullanır.
Kota/ağ hataları gösterilir; ücretli sağlayıcıya otomatik geçiş yoktur.
Rota kredisi yol noktası çiftlerine ve rota uzunluğuna göre artabilir.

Kaynaklar: [Geoapify fiyatlandırma](https://www.geoapify.com/pricing/),
[kredi hesabı](https://www.geoapify.com/pricing-details/),
[Firebase planları](https://firebase.google.com/pricing),
[OCM API](https://www.openchargemap.org/develop/api),
[OSM politikası](https://operations.osmfoundation.org/policies/tiles/).

## Kontroller

```sh
flutter analyze --no-pub
flutter test --no-pub
npm ci --offline
npm run check:moderation
npm run check:rules:offline
npm run test:rules
flutter build ipa --release --no-codesign --no-pub --dart-define-from-file=config/services.local.json
```

Ayrı ve açıkça etkinleştirilen canlı kontrol, örnek kamusal konumlarla üç küçük istek yapar:

```sh
flutter test --no-pub --dart-define-from-file=config/services.local.json --dart-define=CHARGER_LIVE_PROVIDER_CHECK=true tool/check_live_providers.dart
```

`check:rules:offline`, önbellekteki Firestore emulator JAR'ı ile kuralları derler
ve sunucunun RE2 filtresini kontrol eder. JAR yolu gerekirse
`CHARGER_FIRESTORE_EMULATOR_JAR` kullanılır. Bu kontrol, belge yetkilendirme
ve transaction testlerinin yerine geçmez. `test:rules` yalnızca yerel
`demo-charge-r` projesini kullanır; 2026-12-09 tarihinde geliştirici Terminal'inde
10/10 yetkilendirme testi geçti. Java için `JAVA_HOME` veya Android Studio JBR'ı
seçilir. Gerçek sonuçlar ve kalan işler: `SESSION_HANDOFF.txt`.

## Canlı backend için kalanlar

- 2026-12-09 tarihli `check:backend` sonucu: Spark/no-billing (`billing.enabled=false`),
  Firestore Native Standard `eur3`, Email/Password açık ve parola zorunlu. Aynı gün
  yerel Firestore emulator yetkilendirme testleri 10/10 geçti. Bu ayarlar için yeni
  bir canlı okuma gerekiyorsa `npm run check:backend` kullanın; komut yalnızca okur
  ve emulator testlerini çalıştırır. Bu ajan ortamındaki daha sonraki kontrol,
  kullanıcının Terminal oturumundan bağımsız olarak süresi geçmiş CLI kimlik bilgisi
  nedeniyle başarısız oldu.
- Kullanıcı 2026-12-10 tarihinde yalnızca Firestore kuralları ve indekslerini
  başarıyla yayımladığını bildirdi. Ajan ortamındaki ağ kısıtı nedeniyle dağıtım
  sonrası salt okunur doğrulama henüz alınamadı; `npm run inspect:firestore-release`
  ile yerel kuralların eşleştiğini ve iki indeksin `READY` olduğunu doğrulayın.
  Release ayarı `CHARGER_BACKEND_ENABLED=true` içerir; gerçek cihaz akışları ve
  yeni iOS arşivi tamamlanmadan yayın hazır sayılmaz.
- Geoapify anahtarı yenilendi ve canlı kontrol edildi; değeri yalnızca yok sayılan
  `config/services.local.json` dosyasındadır. Yeni bir rotasyon gerekirse anahtarı
  sohbete veya Git'e eklemeyin.
- Üretim Firestore durumunu salt okunur incelemek ve aktif kuralları Git dışındaki
  `build/charge-r-production-firestore.rules` dosyasına almak için
  `npm run inspect:firestore-release` çalıştırın. Bu kontrol dağıtım yapmaz.
- Dağıtım öncesi 2026-12-10 incelemesinde üretimde varsayılan `deny all` kuralı vardı
  ve indeks yoktu; uygulamanın istediği iki yorum indeksi eksikti. Yerel testli
  kurallar ve `firestore.indexes.json` hazır. Yerel kurallar; profil, üyelik,
  moderasyon ve yorum yetkilerini ekliyor.
- `config/services.release.local.json` bu çalışma alanında Git dışı olarak hazırlandı;
  yeni Geoapify anahtarını içerir ve backend'i açar. Üretim Firestore kuralları ve
  indeksleri yayımlanıp doğrulanmadan bu yapılandırmayla derleme yapmayın.
- Yalnızca onaylı kurallar ve indeksleri yayımlamak için kullanılan kapsamlı komut:
  `firebase deploy --only firestore:rules,firestore:indexes --project charge-r`.
- Ajan ortamındaki dağıtım denemesi `serviceusage.googleapis.com` ağ isteğinde
  durmuştu. Kullanıcı daha sonra normal Terminal'de bu scoped deploy'u başarıyla
  tamamladığını bildirdi. Dağıtım sonrası doğrulamayı yine normal Terminal'de yapın.
- Genel `firebase deploy` kullanmayın; `firebase.json` eski functions hedefini de
  koruyor.
- Hesap/doğrulama/silme, cihaz konumu, yol/istasyon verileri ve reddedilen
  yorumların yayınlanmadığı akışı gerçek cihazda kontrol etme.

`firebase.json` eski `functions` girdisini korur. Bu özellikler eski AI
fonksiyonunu kullanmaz. Genel `firebase deploy` komutu eski fonksiyonları da kapsar;
bu geliştirmede backend veya mağaza yayını yapılmadı.

## Veri ve gizlilik

Uygulama tamamen offline değildir. Çevrimiçi hizmetler açıldığında e‑posta,
hesap kimliği ve görünen ad Firebase Authentication tarafından işlenir.
Araç seçimi/yıl/kilometre özel Firestore belgesinde ve hesaba göre ayrılan yerel
önbellekte tutulur; misafir profili hesaba otomatik yüklenmez.
Yorum, puan ve görünen ad herkese açıktır; engel ve şikâyet kayıtları özeldir.

Harita alanı/konum, aranan adres ve yol noktaları sorguyu tamamlamak için ilgili
harita sağlayıcısına gönderilir. Konum izni olmadan elle adres/harita kullanılabilir.
Hesap silme, kişinin yayınlanmış yorumlarını, özel profilini, engel/şikâyet kayıtlarını
ve hesabını silmeyi içerir; bu canlı akış henüz doğrulanmamıştır.

Filtre sözlük tabanlıdır; tüm bağlamsal hakaretleri anlamaz. Kaynak
`config/moderation_policy.json`; değişiklikten sonra
`node tool/generate_moderation.mjs` ve uygulama/sunucu testleri gerekir.
Şikâyet takibi ve moderatör müdahalesi ayrıca işletilmelidir.
Mağaza gizlilik beyanı ve yayınlanan gizlilik sayfası etkin servislerle eşleşmelidir.

Destek: can.turhan.web@gmail.com
