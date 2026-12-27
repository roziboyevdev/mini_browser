# Mini Browser

Flutter'da yozilgan brauzer. Ko'rinishi Google'ning Material 3 Expressive dizaynida, to'q ko'k rangda. Sahifalarni esa Android'da o'zining ichidagi dvigatel – Mozilla GeckoView (Firefox dvigateli) ochadi. Android System WebView ishlatilmaydi.

## Ko'rinishi

| Bosh sahifa | Sahifa ochilganda | Menyu |
|:---:|:---:|:---:|
| <img src="docs/screenshots/bosh_sahifa.png" width="240" alt="Bosh sahifa"> | <img src="docs/screenshots/sahifa.png" width="240" alt="flutter.dev ochilgan"> | <img src="docs/screenshots/menyu.png" width="240" alt="Uch nuqtali menyu"> |

| Tab'lar | Sozlamalar | Dialog |
|:---:|:---:|:---:|
| <img src="docs/screenshots/tablar.png" width="240" alt="Ochiq tab'lar"> | <img src="docs/screenshots/sozlamalar.png" width="240" alt="Sozlamalar"> | <img src="docs/screenshots/dialog.png" width="240" alt="Ma'lumotlarni o'chirish dialogi"> |

Ilova har doim dark rejimda ishlaydi, telefonnikiga qaramaydi.

## Nimalar qila oladi

- **Tab'lar** – bir nechta sahifani ochib, grid'dan almashtirsa bo'ladi
- **Maxfiy rejim** – cookie, kesh va tarix saqlanmaydi. Boshidan yoqilgan turadi
- **Sessiyani tozalash** – olov tugmasini bossangiz cookie va kesh o'chib ketadi
- **Xatcho'p va tarix** – hammasi alohida sahifada
- **Qidiruv tizimi** – Google, DuckDuckGo, Bing yoki Brave, qaysi biri yoqsa
- **Boshqa ilovaga o'tish** – sahifa Play Market yoki telefonni ochmoqchi bo'lsa, oldin sizdan so'raydi

## Ishga tushirish

Flutter o'rnatilgan bo'lishi kerak (Dart 3.13.5 yoki yangiroq).

```bash
git clone https://github.com/roziboyevdev/mini_browser.git
cd mini_browser
flutter pub get
flutter run
```

Release APK (GeckoView katta, shuning uchun har protsessor uchun alohida, arm64 – 100 MB atrofida):

```bash
flutter build apk --release --split-per-abi
```

Test'larni ishlatish:

```bash
flutter test
```

Haqiqiy dvigatel bilan, ulangan telefon yoki emulyatorda:

```bash
flutter test integration_test/server_response_test.dart
```

## Papkalar

```
lib/
├── domain/   model'lar, enum'lar va asosiy qoidalar
├── data/     Gecko, xotira va Android bilan ishlaydigan joyi
└── ui/       ekranlar, widget'lar va theme
```

Android'ga tegishli Kotlin kodi `android/app/src/main/kotlin` ichida.

## Hozircha kamchiliklari

- Android 8.0 yoki yangirog'i kerak
- iPhone'da sahifalarni Gecko emas, tizimning WebKit'i ochadi
- Fayl yuklab olish, kamera, mikrofon va joylashuv ruxsatlari hali yo'q
- Boshqa ilovani ochish faqat Android'da ishlaydi
- Xatcho'p, tarix va sozlamalar ilova yopilsa o'chib ketadi
