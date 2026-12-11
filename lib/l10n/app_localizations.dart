import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../services/app_settings.dart';

class AppLocalizations {
  const AppLocalizations(this.locale);
  final Locale locale;
  bool get isTurkish => locale.languageCode == 'tr';
  static const supportedLocales = [Locale('en'), Locale('tr')];
  static const delegate = _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      AppLocalizations(AppSettings.instance.locale);

  String text(String english, [Map<String, Object> values = const {}]) {
    final stops = RegExp(
      r'^Energy estimate requires at least (\d+) charging stop\(s\)\.$',
    ).firstMatch(english);
    if (stops != null) {
      return text(
        'Energy estimate requires at least {count} charging stop(s).',
        {'count': stops.group(1)!},
      );
    }
    var value = isTurkish ? turkish[english] ?? english : english;
    for (final entry in values.entries) {
      value = value.replaceAll('{${entry.key}}', entry.value.toString());
    }
    return value;
  }

  static const turkish = <String, String>{
    'Stations': 'İstasyonlar',
    'Calculate': 'Hesapla',
    'Route': 'Rota',
    'Profile': 'Profil',
    'Settings': 'Ayarlar',
    'Language': 'Dil',
    'Automatic': 'Otomatik',
    'Türkiye: Turkish · Other regions: English':
        'Türkiye: Türkçe · Diğer bölgeler: İngilizce',
    'Map appearance': 'Harita görünümü',
    'Standard': 'Standart',
    'Night': 'Gece',
    'Location settings': 'Konum ayarları',
    'Manage location access on your device':
        'Cihazınızın konum izinlerini yönetin',
    'Settings could not be saved.': 'Ayarlar kaydedilemedi.',
    'Location settings could not be opened.': 'Konum ayarları açılamadı.',
    'Explore while you charge': 'Şarj olurken keşfet',
    'Along your route': 'Rotan boyunca',
    'Stations & places': 'Şarj ve keşif',
    'Places in this area': 'Bu alandaki noktalar',
    '{count} places · Tap to explore': '{count} nokta · Keşfetmek için dokunun',
    'More map controls': 'Diğer harita araçları',
    'Charging': 'Şarj',
    'Restaurant': 'Restoran',
    'Fast food': 'Fast food',
    'Coffee': 'Kafe',
    'Shopping mall': 'AVM',
    'Entertainment': 'Eğlence',
    'What would you like to do while charging?':
        'Şarj sırasında ne yapmak istersiniz?',
    'Nearby businesses are matched within 250 m of safe charging stations.':
        'Yakındaki işletmeler güvenli şarj istasyonlarının 250 m çevresinde eşleştirilir.',
    'All': 'Tümü',
    'Search places or address': 'Mekan veya adres ara',
    'Search': 'Ara',
    'Food': 'Yemek',
    'Shopping': 'Alışveriş',
    'Market': 'Market',
    'Restroom': 'WC',
    'Rest area': 'Dinlenme',
    'Pet friendly': 'Evcil hayvan',
    'Family friendly': 'Aile dostu',
    'While Your Car Charges': 'Aracınız Şarj Olurken',
    'Distances are straight-line; walking routes are unavailable.':
        'Mesafeler kuş uçuşudur; yürüme rotası verisi mevcut değil.',
    'Walking directions': 'Yürüyüş tarifi',
    'Charging type: {type}': 'Şarj tipi: {type}',
    'Network: {name}': 'Şarj ağı: {name}',
    'Charging stations and places in this area':
        'Bu alandaki şarj istasyonları ve mekanlar',
    'Sign in and verify your email before posting a review.':
        'Yorum yapmak için giriş yapın ve e-postanızı doğrulayın.',
    'Use a valid, respectful display name in your account.':
        'Hesabınızda geçerli, saygılı bir görünen ad kullanın.',
    'Please sign in to block a user.': 'Kullanıcı engellemek için giriş yapın.',
    'Please sign in to report a review.': 'Yorum bildirmek için giriş yapın.',
    'My location': 'Konumum',
    'Refresh area': 'Alanı yenile',
    'Show full route': 'Rotanın tamamını göster',
    'Zoom in': 'Yakınlaştır',
    'Zoom out': 'Uzaklaştır',
    'Details & reviews': 'Detaylar ve yorumlar',
    'Places within 1 km of map centre':
        'Harita merkezinin 1 km çevresindeki mekanlar',
    'Select a station to explore nearby places':
        'Yakınındaki mekanları görmek için istasyon seçin',
    'Places within 1 km of {station}':
        '{station} istasyonunun 1 km çevresindeki mekanlar',
    '{count} stations · {places} places': '{count} istasyon · {places} mekan',
    'Charging stations and nearby places on your route':
        'Rotanızdaki şarj istasyonları ve yakınlarındaki mekanlar',
    'Zoom in or move the map to discover more places.':
        'Daha fazla mekan keşfetmek için haritayı yakınlaştırın veya kaydırın.',
    'No stations found here. Move the map to explore.':
        'Bu alanda istasyon bulunamadı. Haritayı kaydırarak keşfedin.',
    'No places found near these stations.':
        'Bu istasyonların yakınında mekan bulunamadı.',
    'Some map information could not be loaded. Try again later.':
        'Bazı harita bilgileri yüklenemedi. Daha sonra yeniden deneyin.',
    'Nearby places could not be loaded.': 'Yakındaki mekanlar yüklenemedi.',
    'Location is unavailable. You can explore by moving the map.':
        'Konum alınamadı. Haritayı kaydırarak keşfedebilirsiniz.',
    'Your location': 'Bulunduğunuz konum',
    'Start': 'Başlangıç',
    'Destination': 'Varış',
    'Route Planner': 'Rota Planlayıcı',
    'Save your vehicle in Profile to estimate this journey.':
        'Yolculuğu hesaplamak için Profil bölümünde aracınızı kaydedin.',
    'Open Profile': 'Profili aç',
    'Current location': 'Mevcut konum',
    'Search start address': 'Başlangıç adresini ara',
    'Search destination address': 'Varış adresini ara',
    'Use current location as start': 'Başlangıç için mevcut konumumu kullan',
    'Finding your location…': 'Konumunuz bulunuyor…',
    'Your starting point': 'Başlangıç konumunuz',
    'Location could not be found. Try again or enter an address.':
        'Konum bulunamadı. Yeniden deneyin veya adres girin.',
    'Address search could not be completed. Please try again.':
        'Adres araması tamamlanamadı. Yeniden deneyin.',
    'No addresses found. Try a more specific search.':
        'Adres bulunamadı. Daha ayrıntılı bir arama deneyin.',
    'Starting battery (%)': 'Başlangıç şarjı (%)',
    'Average speed (km/h)': 'Ortalama hız (km/sa)',
    'Temperature (°C)': 'Sıcaklık (°C)',
    'Drive mode': 'Sürüş modu',
    'eco': 'Eko',
    'normal': 'Normal',
    'sport': 'Spor',
    'low': 'Düşük',
    'medium': 'Orta',
    'high': 'Yüksek',
    'Climate control': 'Klima',
    'Climate intensity': 'Klima seviyesi',
    'Low': 'Düşük',
    'Medium': 'Orta',
    'High': 'Yüksek',
    'Charging stops (0–8)': 'Şarj durağı sayısı (0–8)',
    'Minimum arrival battery (%)': 'Varışta en az şarj (%)',
    'Plan Route': 'Rotayı hesapla',
    'Journey estimate': 'Yolculuk tahmini',
    'Road distance: {distance} km': 'Yol mesafesi: {distance} km',
    'Starting estimated range: {range} km':
        'Başlangıçtaki tahmini menzil: {range} km',
    'Estimated arrival: {charge}% · {range} km remaining':
        'Tahmini varış şarjı: %{charge} · Kalan menzil: {range} km',
    'Arrive about {arrival}% · Charge to at least {departure}%':
        'Tahmini varış: %{arrival} · En az %{departure} şarj edin',
    'Estimates use the saved vehicle and selected conditions. Traffic, elevation, weather changes and real battery condition can affect range.':
        'Tahminler kayıtlı aracınızı ve seçilen koşulları kullanır. Trafik, yükselti, hava değişimi ve bataryanın gerçek durumu menzili etkileyebilir.',
    'Open in Maps': 'Haritalarda aç',
    'Maps could not be opened.': 'Haritalar açılamadı.',
    'Choose between 0 and 8 charging stops.':
        '0 ile 8 arasında şarj durağı seçin.',
    'The journey could not be calculated. Check the addresses, location permission and connection.':
        'Yolculuk hesaplanamadı. Adresleri, konum iznini ve bağlantınızı kontrol edin.',
    'Energy estimate requires at least {count} charging stop(s).':
        'Enerji tahminine göre en az {count} şarj durağı gerekiyor.',
    'No charging station was found for this plan.':
        'Bu plan için şarj istasyonu bulunamadı.',
    'A charging leg exceeds the estimated battery range. Try more stops or a different station.':
        'Bir rota bölümü tahmini menzili aşıyor. Durak sayısını artırın veya farklı bir istasyon deneyin.',
    'The next road leg cannot be reached with one charge.':
        'Rotanın bir sonraki bölümüne tek şarjla ulaşılamıyor.',
    'Vehicle Profile': 'Araç Profili',
    'Brand': 'Marka',
    'Model': 'Model',
    'Version': 'Versiyon',
    'Vehicle year': 'Model yılı',
    'Select year': 'Yıl seçin',
    'Select Year': 'Yıl seçin',
    'Mileage (km)': 'Kilometre (km)',
    'Estimated battery health: {health}%': 'Tahmini batarya sağlığı: %{health}',
    'Save': 'Kaydet',
    'Saving…': 'Kaydediliyor…',
    'Done': 'Tamam',
    'Vehicle profile saved': 'Araç profili kaydedildi',
    'Vehicle profile could not be saved. Please try again.':
        'Araç profili kaydedilemedi. Yeniden deneyin.',
    'Calculate Range': 'Menzil Hesapla',
    'Failed to load vehicles': 'Araçlar yüklenemedi',
    'No profile vehicle set. You can still calculate manually.':
        'Kayıtlı araç yok. Elle araç seçerek hesaplayabilirsiniz.',
    'Using profile vehicle': 'Profildeki araç kullanılıyor',
    'Battery health: {health}%': 'Batarya sağlığı: %{health}',
    'Manual Vehicle Override (optional)': 'Farklı araç seç (isteğe bağlı)',
    'Select Model': 'Model seçin',
    'Select Version': 'Versiyon seçin',
    'Use Profile Vehicle': 'Profildeki aracı kullan',
    'Driving': 'Sürüş',
    'Speed: {speed} km/h': 'Hız: {speed} km/sa',
    'Battery': 'Batarya',
    'Charge: {charge}%': 'Şarj: %{charge}',
    'Environment': 'Çevre koşulları',
    'Outside temperature: {temperature}°C': 'Dış sıcaklık: {temperature}°C',
    'Climate On': 'Klima açık',
    'Result': 'Sonuç',
    'Select a vehicle (profile or manual) to calculate':
        'Hesaplamak için profilinizden veya elle bir araç seçin',
    'Vehicle: {vehicle}': 'Araç: {vehicle}',
    'Applied battery health: {health}%':
        'Hesaplamadaki batarya sağlığı: %{health}',
    'Search model': 'Model ara',
    'Search version': 'Versiyon ara',
    'Listed power: {power} kW': 'Belirtilen güç: {power} kW',
    'Check connector compatibility and current availability before travelling.':
        'Yola çıkmadan önce soket uyumluluğunu ve güncel müsaitliği kontrol edin.',
    'Navigate': 'Yol tarifi al',
    'Places within 1 km': '1 km çevresindeki mekanlar',
    'Nearby locations by straight-line distance; walking access may differ.':
        'Mekanlar kuş uçuşu mesafeye göredir; yürüme mesafesi değişebilir.',
    'Places could not be loaded. Retry': 'Mekanlar yüklenemedi. Yeniden dene',
    'No places were returned for this area.': 'Bu alanda mekan bulunamadı.',
    'Account': 'Hesap',
    'Sign in to save your vehicle privately across devices and post reviews.':
        'Aracınızı cihazlar arasında güvenle saklamak ve yorum yapmak için giriş yapın.',
    'Sign in / Create account': 'Giriş yap / Hesap oluştur',
    'Your account': 'Hesabınız',
    'Check your email to verify your account before posting reviews.':
        'Yorum yapmadan önce e-postanızdan hesabınızı doğrulayın.',
    'Verify your email before publishing a review.':
        'Yorum yayınlamadan önce e-postanızı doğrulayın.',
    'Resend verification email': 'Doğrulama e-postasını yeniden gönder',
    'Verification email sent.': 'Doğrulama e-postası gönderildi.',
    'I have verified my email': 'E-postamı doğruladım',
    'Blocked reviewers': 'Engellenen kullanıcılar',
    'Sign out': 'Çıkış yap',
    'Delete account': 'Hesabı sil',
    'Delete account?': 'Hesap silinsin mi?',
    'Your saved cloud vehicle, reviews and account will be deleted. Enter your password to confirm.':
        'Buluttaki aracınız, yorumlarınız ve hesabınız silinecek. Onaylamak için parolanızı girin.',
    'Account deleted.': 'Hesap silindi.',
    'Cancel': 'Vazgeç',
    'Delete': 'Sil',
    'Password': 'Parola',
    'Create account': 'Hesap oluştur',
    'Sign in': 'Giriş yap',
    'Display name': 'Görünen ad',
    'Email': 'E-posta',
    'Choose a respectful display name of 2–36 characters.':
        '2–36 karakter uzunluğunda, saygılı bir görünen ad seçin.',
    'Use at least 8 password characters and accept the review guidelines.':
        'En az 8 karakterli bir parola kullanın ve yorum kurallarını kabul edin.',
    'Enter your email address first.': 'Önce e-posta adresinizi girin.',
    'If the account is eligible, a password reset email will arrive.':
        'Hesap uygunsa parola sıfırlama e-postası gönderilecek.',
    'I agree to the review guidelines and respectful participation.':
        'Yorum kurallarını ve saygılı katılım koşullarını kabul ediyorum.',
    'Read review guidelines': 'Yorum kurallarını oku',
    'Your vehicle profile is private to your account. Your display name, reviews and ratings are public. Location searches are sent to the map providers.':
        'Araç profiliniz hesabınıza özeldir. Görünen adınız, yorumlarınız ve puanlarınız herkese açıktır. Konum aramaları harita sağlayıcılarına gönderilir.',
    'Already have an account? Sign in': 'Zaten hesabınız var mı? Giriş yapın',
    'Create an account': 'Hesap oluştur',
    'Forgot password?': 'Parolamı unuttum',
    'Review guidelines': 'Yorum kuralları',
    'Review guidelines & support': 'Yorum kuralları ve destek',
    'Contact support': 'Desteğe ulaş',
    'Close': 'Kapat',
    'Blocked reviewers could not be loaded.':
        'Engellenen kullanıcılar yüklenemedi.',
    'No blocked reviewers.': 'Engellenen kullanıcı yok.',
    'Could not unblock the reviewer. Please try again.':
        'Kullanıcının engeli kaldırılamadı. Yeniden deneyin.',
    'Unblock': 'Engeli kaldır',
    'Account services are currently unavailable.':
        'Hesap hizmetleri şu anda kullanılamıyor.',
    'Please sign in again.': 'Lütfen yeniden giriş yapın.',
    'Use a stronger password.': 'Daha güçlü bir parola kullanın.',
    'Enter a valid email address.': 'Geçerli bir e-posta adresi girin.',
    'Too many attempts. Please try later.':
        'Çok fazla deneme yapıldı. Daha sonra yeniden deneyin.',
    'Please check your internet connection.':
        'İnternet bağlantınızı kontrol edin.',
    'This sign-in method is currently unavailable.':
        'Bu giriş yöntemi şu anda kullanılamıyor.',
    'The account action could not be completed. Check your details and try again.':
        'Hesap işlemi tamamlanamadı. Bilgilerinizi kontrol edip yeniden deneyin.',
    'The account action could not be completed. Please try again.':
        'Hesap işlemi tamamlanamadı. Yeniden deneyin.',
    'Charge-R community reviews': 'Charge-R topluluk yorumları',
    'Community reviews are currently unavailable.':
        'Topluluk yorumları şu anda kullanılamıyor.',
    'Rating summary could not be loaded.': 'Puan özeti yüklenemedi.',
    'Loading ratings…': 'Puanlar yükleniyor…',
    'No ratings yet.': 'Henüz puan yok.',
    '{average} / 5 · {count} rating(s)': '{average} / 5 · {count} puan',
    'Reviews could not be loaded. Please try again later.':
        'Yorumlar yüklenemedi. Daha sonra yeniden deneyin.',
    'No visible reviews yet.': 'Henüz görüntülenebilir yorum yok.',
    'Reviewer blocked. Their reviews are hidden.':
        'Kullanıcı engellendi. Yorumları gizlendi.',
    'Report received. Thank you.': 'Bildiriminiz alındı. Teşekkürler.',
    'The action could not be completed. Please try again.':
        'İşlem tamamlanamadı. Yeniden deneyin.',
    'Report offensive content': 'Uygunsuz içerik bildir',
    'Report spam': 'Spam bildir',
    'Block reviewer': 'Kullanıcıyı engelle',
    '{count} stars': '{count} yıldız',
    'Share your own experience with the place. Respectful negative feedback is welcome. Profanity, personal insults, harassment, threats, private personal information and spam are not allowed. Turkish and English reviews are screened before publication. Filtering has limits: report inappropriate reviews and block their authors. Reports are reviewed by the operator. You can edit or delete your own review. Ratings reflect Charge-R community reviews, not a provider rating. Support: can.turhan.web@gmail.com.':
        'Mekanla ilgili kendi deneyiminizi paylaşın. Saygılı olumsuz eleştirilere yer verilir. Küfür, kişisel hakaret, taciz, tehdit, özel kişisel bilgi ve spam yasaktır. Türkçe ve İngilizce yorumlar yayınlanmadan önce filtrelenir. Filtrenin sınırları vardır: uygunsuz yorumları bildirin ve yazarlarını engelleyin. Bildirimler uygulama yöneticisi tarafından incelenir. Kendi yorumunuzu düzenleyebilir veya silebilirsiniz. Puanlar harita sağlayıcısının puanını değil, Charge-R topluluk değerlendirmelerini yansıtır. Destek: can.turhan.web@gmail.com.',
  };
}

extension LocalizedContext on BuildContext {
  String t(String english, [Map<String, Object> values = const {}]) =>
      AppLocalizations.of(this).text(english, values);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();
  @override
  bool isSupported(Locale locale) =>
      const ['en', 'tr'].contains(locale.languageCode);
  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(AppLocalizations(locale));
  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
