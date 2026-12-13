# GIF Widget (iPad)

App iPad qui affiche un GIF dans un widget de l'écran d'accueil.

## Build (Mac requis)

```bash
brew install xcodegen
xcodegen generate
open GifWidget.xcodeproj
```

Dans Xcode :
1. Choisir son équipe (Signing & Capabilities) pour les deux cibles.
2. Remplacer `com.example` et `group.com.example.gifwidget` par ses propres identifiants
   (`project.yml` + `Shared/GifStore.swift`), puis relancer `xcodegen generate`.
3. Lancer sur un iPad (iOS 17+).

## Utilisation

1. Ouvrir l'app, choisir un GIF (Photos ou Fichiers).
2. Appui long sur l'écran d'accueil → `+` → « GIF Widget ».

## Animation

WidgetKit n'anime pas les GIF. Le widget empile les frames et les révèle à tour de rôle
grâce à `_clockHandRotationEffect`, l'API non documentée des widgets Horloge
(`GifWidgetExtension/ClockRotation.swift`) : l'animation est continue, au rythme du GIF.

- API privée : risque de refus sur l'App Store et de casse dans une future version d'iOS.
- Mémoire du widget limitée : 60 frames max, résolution réduite selon le nombre de frames.
