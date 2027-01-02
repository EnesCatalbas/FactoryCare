# FactoryCare

Fabrika bakım ve arıza yönetimi için Flutter/Android uygulaması (Firebase Authentication + Cloud Firestore). Prompt Driven Development (PDD) yöntemiyle, Claude Opus 5.6 kullanılarak geliştirildi.

- Kurulum, ilk Admin, Rules ve uçtan uca testler: [`docs/firebase-setup.md`](docs/firebase-setup.md)
- PDD promptları ve projeyi kurma sırası: [`prompts/README.md`](prompts/README.md)
- Şartname dizini: [`docs/README.md`](docs/README.md)

```
flutter pub get
flutter analyze
flutter test
flutter run
```

`android/app/google-services.json` commit edilmez; dosya yoksa uygulama açılışta yapılandırma hatası gösterir.
