# Tarif Dolabı

Buzdolabının fotoğrafından malzemeleri tanıyan, tazeliklerini değerlendiren ve eldekilerle yapılabilecek tarifleri öneren bir mobil uygulama. Evdeki gıda israfını azaltmayı hedefliyor. Kocaeli Üniversitesi Bilgisayar Mühendisliği bitirme projesi olarak iki kişilik ekiple geliştirildi.

## Ne yapıyor?

1. **Malzemeleri tanır.** Kullanıcı buzdolabının fotoğrafını çeker, YOLOv8 modeli içindeki malzemeleri bulur ve envantere ekler.
2. **Tazeliği değerlendirir.** Ayrı bir görüntü sınıflandırma modeli ürünün tazelik skorunu hesaplar. Tazeliği azalan ürünler "Kritik Tarif" önerilerinde öne çıkar.
3. **Tarif önerir ve görsel üretir.** Envanterdeki malzeme adları Gemini API'ye gönderilir. Gemini adım adım tarifi ve tarif için bir yemek görseli üretir.
4. **Ana sayfada tarif kartları sunar.** Hızlı, kritik, "sadece elinde olanlarla" ve diyet tarifleri kartlar hâlinde listelenir.

Modeller telefonda çalışır (TFLite). Kullanıcının fotoğrafı cihazdan çıkmaz, Gemini'ye yalnızca malzeme adları gider.

## Kullanılan teknolojiler

| Katman | Teknoloji |
| :--- | :--- |
| Mobil arayüz | Flutter, Dart, Material 3 |
| Malzeme tespiti | YOLOv8, TFLite (`tflite_flutter`) |
| Tazelik analizi | Görüntü sınıflandırma modeli, TFLite |
| Tarif ve görsel üretimi | Google Gemini API (`gemini-2.5-flash`, `gemini-2.5-flash-image`) |
| Görüntü | `image_picker`, `image` |
| Yapılandırma | `flutter_dotenv` |

Modeller `assets/models/` altında: `best_float32.tflite` (malzeme tespiti), `model.tflite` (tazelik) ve `labels.txt` (sınıf etiketleri).

## Proje yapısı

```text
lib/
├── models/      # Veri modelleri (FoodItem, Recipe)
├── screens/     # Ekranlar: ana sayfa, envanter, YZ Şef
├── services/    # Gemini API bağlantısı
└── main.dart    # Uygulama girişi ve ortak durum yönetimi
assets/models/   # TFLite modelleri ve etiketler
```

## Kurulum

Flutter gerekir. Proje Dart 3.11.1 ve üzerini kullanıyor, bu sürüm Flutter ile birlikte gelir.

```bash
git clone https://github.com/ssenak0/tarif_dolabi_bitirme_projesi.git
cd tarif_dolabi_bitirme_projesi
flutter pub get
cp .env.example .env
```

`.env` dosyasını açıp kendi Gemini API anahtarını yaz. Anahtarı [Google AI Studio](https://aistudio.google.com/apikey) üzerinden alabilirsin.

```text
GEMINI_API_KEY=anahtarini_buraya_yaz
```

`.env` dosyası Git'e eklenmez. Uygulama başlarken bu dosyayı okur, dosya yoksa derleme hata verir.

Sonra uygulamayı bir telefonda ya da emülatörde çalıştır:

```bash
flutter run
```

## Çalışma akışı

1. Kullanıcı Envanter ekranından kamerayı açıp buzdolabını fotoğraflar.
2. TFLite modelleri malzemeleri ve tazeliklerini bulur, envanter listesi güncellenir.
3. "Ne Pişirmeliyim?" düğmesine basılınca malzeme adları Gemini'ye gönderilir.
4. Üretilen tarifler YZ Şef ekranında gösterilir.

## Ekip

- Sena Köseoğlu ([@ssenak0](https://github.com/ssenak0))
- Reyhan K. ([@ReyhanK04](https://github.com/ReyhanK04))

Kocaeli Üniversitesi Bilgisayar Mühendisliği.
