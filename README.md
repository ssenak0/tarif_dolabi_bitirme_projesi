# 🥗 Tarif Dolabı (AI-Powered Smart Kitchen Assistant)

**Tarif Dolabı**, evdeki gıda israfını azaltmak ve mutfak yönetimini dijitalleştirmek amacıyla geliştirilmiş, **Yapay Zeka (AI)** destekli bir akıllı mutfak asistanıdır. Kocaeli Üniversitesi Bilgisayar Mühendisliği bitirme projesi kapsamında geliştirilen bu uygulama; nesne tespiti ve doğal dil işleme teknolojilerini harmanlayarak kullanıcıya modern bir mutfak deneyimi sunar.

---

## 🚀 Öne Çıkan Özellikler

* **🔍 Akıllı Nesne Tespiti (YOLOv8):** Buzdolabındaki malzemeleri (meyve, sebze vb.) fotoğraf üzerinden gerçek zamanlı olarak tanır ve envantere kaydeder.
* **🍎 Tazelik & Durum Analizi:** Tespit edilen ürünlerin tazelik durumlarını analiz ederek kullanıcıyı bilgilendirir.
* **👨‍🍳 Gemini AI Mutfak Şefi:** Envanterdeki malzemelere göre kullanıcıya özel, adım adım yemek tarifleri üretir.
* **📱 Dinamik Navigasyon:** TFLite analizi bittiğinde otomatik olarak envanter güncellenir ve tarif üretildiğinde kullanıcı doğrudan "YZ Şef" sekmesine yönlendirilir.
* **📦 Dijital Envanter Yönetimi:** Stoktaki ürünlerin takibini kolaylaştıran, görsel uyarılar içeren modern bir liste yapısı.

---

## 🛠️ Kullanılan Teknolojiler & Kütüphaneler

| Katman | Teknoloji / Kütüphane |
| :--- | :--- |
| **Frontend** | Flutter (Dart) - Material 3 |
| **Yapay Zeka (Vision)** | YOLOv8 (TFLite Inference) |
| **Yapay Zeka (LLM)** | Google Gemini Pro API |
| **Görüntü İşleme** | `image_picker`, `tflite_flutter`, `image` |
| **Mimari** | Clean UI & Callback-Driven State Management |
| **Güvenlik** | `flutter_dotenv` (.env konfigürasyonu) |

---

## 📂 Proje Dizin Yapısı

```text
lib/
├── models/          # Veri modelleri (FoodItem, Recipe)
├── screens/         # Arayüz sayfaları (Home, Inventory, AI Chef)
├── services/        # Dış servisler (GeminiService - API Bağlantısı)
└── main.dart        # Uygulama akışı ve Merkezi State yönetimi
⚙️ Kurulum ve Çalıştırma Rehberi
Projeyi kendi yerel ortamınızda çalıştırmak için aşağıdaki adımları izleyin:

## 1. Projeyi Klonlayın
Bash
git clone [https://github.com/ssenak0/tarif_dolabi_bitirme_projesi.git](https://github.com/ssenak0/tarif_dolabi_bitirme_projesi.git)
cd tarif_dolabi_bitirme_projesi

##2. Bağımlılıkları Yükleyin

Bash
flutter pub get
## 3. API Anahtarını Yapılandırın

Projenin ana dizinine (root) bir .env dosyası oluşturun ve Gemini API anahtarınızı içine ekleyin:

Plaintext
GEMINI_API_KEY=SİZİN_API_ANAHTARINIZ
## 4. Varlıkları (Assets) Kontrol Edin

assets/models/ klasörü altında şu dosyaların olduğundan emin olun:

best_float32.tflite (YOLOv8 Modeli)

labels.txt (Sınıf Etiketleri)

## 5. Uygulamayı Başlatın

Bash
flutter run
🔄 Çalışma Mantığı (Data Flow)
Tarama: Kullanıcı InventoryScreen üzerinden kamerayı açar ve buzdolabını fotoğraflar.

Analiz: TFLite modeli resimdeki nesneleri yakalar ve merkezi envanter listesine ekler.

Tarif Üretimi: "Ne Pişirmeliyim?" butonuna basıldığında, eldeki malzemeler Gemini AI'a gönderilir.

Sunum: Üretilen tarifler AiChefScreen sayfasına otomatik olarak aktarılır ve kullanıcıya sunulur.

## 👩‍💻 Geliştirici Ekibi
Sena - Kocaeli Üniversitesi Bilgisayar Mühendisliği Öğrencisi

Reyhan  - Kocaeli Üniversitesi Bilgisayar Mühendisliği Öğrencisi - Geliştirici / Takım Arkadaşı

## 🎓 Akademik Not
Bu çalışma, modern mobil uygulama geliştirme teknikleri ile uç cihazlarda (Edge AI) yapay zeka entegrasyonu üzerine bir araştırma ve uygulama projesidir.


---
