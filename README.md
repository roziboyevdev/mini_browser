# Mini Browser

Flutter'da yozilgan kichkina brauzer. Ko'rinishi huddi Chrome'dagidek, lekin ichida bitta qo'shimcha narsasi bor: saytlarga o'zini boshqa telefon qilib ko'rsata oladi. Masalan, qo'lingizda oddiy telefon bo'lsa ham sayt sizni Galaxy S24 Ultra deb o'ylaydi.

## Ko'rinishi

| Bosh sahifa | Sahifa ochilganda | Menyu |
|:---:|:---:|:---:|
| <img src="docs/screenshots/bosh_sahifa.png" width="240" alt="Bosh sahifa"> | <img src="docs/screenshots/sahifa.png" width="240" alt="flutter.dev ochilgan"> | <img src="docs/screenshots/menyu.png" width="240" alt="Uch nuqtali menyu"> |

| Tab'lar | Sozlamalar | Qurilma profili |
|:---:|:---:|:---:|
| <img src="docs/screenshots/tablar.png" width="240" alt="Ochiq tab'lar"> | <img src="docs/screenshots/sozlamalar.png" width="240" alt="Sozlamalar"> | <img src="docs/screenshots/qurilma_profili.png" width="240" alt="Qurilma profili"> |

Dark rejim ham bor, telefonnikiga qarab o'zi almashadi:

<img src="docs/screenshots/dark_rejim.png" width="240" alt="Dark rejim">

## Nimalar qila oladi

- **Tab'lar** – bir nechta sahifani ochib, grid'dan almashtirsa bo'ladi
- **Maxfiy rejim** – cookie, kesh va tarix saqlanmaydi. Boshidan yoqilgan turadi
- **Sessiyani tozalash** – olov tugmasini bossangiz cookie va kesh o'chib ketadi
- **Xatcho'p va tarix** – hammasi alohida sahifada
- **Qidiruv tizimi** – Google, DuckDuckGo, Bing yoki Brave, qaysi biri yoqsa
- **Boshqa ilovaga o'tish** – sahifa Play Market yoki telefonni ochmoqchi bo'lsa, oldin sizdan so'raydi

## Qurilma profili

Eng asosiy narsasi shu. Sozlamalar → Qurilma profili'ga kirasiz va:

1. Telefon modelini tanlaysiz (Galaxy S25, Pixel 9, Xiaomi 14 va boshqalar)
2. Android versiyasini tanlaysiz (11 dan 16 gacha)
3. Chrome versiyasini tanlaysiz
4. Saqlaysiz, bo'ldi

Har safar tanlab o'tirgingiz kelmasa **Tasodifiy profil**'ni yoqib qo'ying, saytga har kirganda o'zi yangi qurilma tanlaydi. Xohlasangiz User-Agent'ni qo'lda yozsa ham bo'ladi.

> **Bilib qo'ying:** bu faqat User-Agent va Client Hints'ni almashtiradi. IP manzil, cookie, ekran o'lchami va WebGL haqiqiy qurilmanikicha qoladi. Ya'ni bu to'liq anonimlik emas.

## Ishga tushirish

Flutter o'rnatilgan bo'lishi kerak (Dart 3.13.5 yoki yangiroq).

```bash
git clone https://github.com/roziboyevdev/mini_browser.git
cd mini_browser
flutter pub get
flutter run
```

Test'larni ishlatish:

```bash
flutter test
```

## Papkalar

```
lib/
├── domain/   model'lar, enum'lar va asosiy qoidalar
├── data/     WebView, xotira va Android bilan ishlaydigan joyi
└── ui/       ekranlar, widget'lar va theme
```

Android'ga tegishli Kotlin kodi `android/app/src/main/kotlin` ichida.

## Hozircha kamchiliklari

- Qurilma profili va boshqa ilovani ochish faqat Android'da ishlaydi
- Xatcho'p, tarix va sozlamalar ilova yopilsa o'chib ketadi, faqat qurilma profillari saqlanib qoladi
