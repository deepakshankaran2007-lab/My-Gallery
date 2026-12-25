# My Gallery

A Flutter photo/video organizer for Android and web. Features include media import, photo grid and zoom viewer, video playback, albums, favorites, search, item management, and a PIN-gated private folder.

## Run locally

```bash
flutter pub get
flutter run
```

## Build

```bash
flutter build apk --release
flutter build web --release
```

## GitHub Actions

The workflows in `.github/workflows` build an Android APK and a web bundle on pushes and pull requests. Enable GitHub Pages and publish the `build/web` artifact to host the web version.

## Storage and privacy

Imported media and album metadata are stored locally using SharedPreferences. There is no cloud sync or account login. Large media collections may exceed browser/device preference storage limits; this starter implementation is best for modest collections. The private folder is a basic in-app PIN gate, not encrypted secure storage. Change the default PIN (`1234`) before treating it as private.
