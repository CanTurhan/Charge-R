# Değişiklikler

## 2026-12-11 — Akıllı şarj keşfi ve harita görünümü

- Harita üstüne açık arama çubuğu ve kompakt, yatay kaydırılabilir beyaz filtre kartları.
- AC ve DC istasyonları farklı mercan/mor çift halkalı kısa saplı işaretçilerle gösterilir; doğrulanabilir tür bilgisi yoksa nötr işaretçi kullanılır.
- Rota tercihlerinde kahve, yemek, alışveriş, market ve diğer olanakları seçme; güvenli rota koridorundaki istasyonları, gerçek sağlayıcıdan gelen 250 m işletme eşleşmelerine göre sıralama.
- Şarj durağı altında gerçek işletme adı/kategorisi ve kuş uçuşu mesafe; ayrı yürüyüş tarifi.
- TestFlight için kaynak sürümü 1.0.2+8.

## 2026-12-10 — Harita ve dil güncellemesi (geliştirme)

- Stations ve rota için ortak harita: logoya uygun sarı şimşekli şarj işaretleri,
  restoran/kafe/fast food/AVM/eğlence simgeleri, kategori filtreleri ve detay kartı.
- Rota boyunca birden fazla istasyonun çevresindeki mekanları birlikte yükleme;
  istasyon seçerken ve haritayı kaydırırken mevcut rota/mekanları koruma.
- Yoğun alanlarda ekran uzaklığına göre işaret grupları; şarj/kategori simgeleri
  ve adet, gruptaki tüm mekanları ayrı seçebilme, yakınlaştırınca ayrışan işaretler.
  Daha küçük harita başlığı ve sadeleştirilen kontroller.
- Mevcut konumu rota başlangıcı olarak hemen seçme; adres/koordinat gösterimi,
  konum izni reddinde elle adres ve geç yanıtların yeni adresi değiştirmemesi.
- Profil içinden Ayarlar; kalıcı Türkçe/İngilizce/otomatik dil ve standart/gece
  haritası, cihaz konum ayarları ve taşınan hesap seçenekleri.
- Bölgeye göre ilk dil: Türkiye'de Türkçe, diğer ülkelerde İngilizce.
- 66 uygulama testi; dar ekranda büyük yazıyla ve çevrimdışı görsel kontroller.

## 1.0.0+3 — 2026‑12‑09 (geliştirme)

- Kayıtlı araç ve yolculuk koşullarıyla gerçek yol bölümlerini kullanan tahmini
  menzil, varış bataryası ve şarj durağı hesabı.
- Şarj istasyonu çevresinde restoran, fast food, kahve ve AVM; haritayı sürükleyerek
  yeni bölgeyi keşfetme, kategori filtreleri, ayrıntılar ve veri atıfları.
- E‑posta üyeliği/doğrulama, hesaba özel araç profili ve hesap silme akışları.
- Türkçe/İngilizce yorum ve puan; istemci/sunucu küfür filtresi, yorum düzenleme,
  silme onayı, şikâyet ve engelleme.
- Eski adres koordinatları, profil değişimi ve hesap önbelleği ayrımı düzeltmeleri.
- Ücretsiz servis yapılandırması, önbellek, kota/ağ hataları ve kapalı varsayılan canlı backend.
- iOS 15 minimum hedef; eski SwiftPM Firebase/CocoaPods çift bağlama sorunu giderildi.
- 51 uygulama testi, 10 Firestore yetkilendirme testi; ortak filtre derlemesi ve
  22 sunucu RE2 örneği.
- Geoapify anahtarı yerel yapılandırmaya eklendi; adres/rota/mekân servisleri canlı doğrulandı.

Canlı backend, iOS arşivi ve yayın durumu `SESSION_HANDOFF.txt` içindedir.
