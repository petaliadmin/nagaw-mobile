# Nagaw mobile (v2)

Caisse et gestion de boutique pour les commerçants de l'UEMOA : **simple, rapide, légère**.
Application Flutter construite à partir de la maquette « Nagaw v2 — moderne, simple, identité UEMOA ».

## Parcours livré

| # | Écran | Ce qu'il fait |
|---|---|---|
| 1 | Connexion | Code vendeur à 4 chiffres, clavier géant, secousse si le code est faux |
| 2 | Accueil | Ventes du jour (montant animé), gros bouton « Nouvelle vente », stock bas, dernières ventes |
| 3 | Caisse | Scan caméra (EAN-13/8, UPC-A, Code 128), lecteur USB/Bluetooth ou saisie, panier |
| 4 | Encaisser | Espèces (monnaie à rendre), Wave, Orange Money, crédit client, reçu WhatsApp |
| 5 | Vente validée | Coche animée et losanges ; nouvelle vente en un geste |

Règles reprises des specs du projet : UPC-A et EAN-13 (0 + 12) = même code ; code inconnu gardé tel quel ;
seuls gérant et propriétaire créent un produit depuis la caisse (ADR-036), le vendeur voit « Demandez au gérant » ;
la caisse exige internet (ADR-057) : en cas d'échec, le panier est conservé.

## Démarrer

Prérequis : Flutter **3.27 ou plus récent**.

```bash
git clone https://github.com/petaliadmin/nagaw-mobile.git
cd nagaw-mobile

# 1. Générer les dossiers Android / iOS (une seule fois ; lib/ n'est pas écrasé)
flutter create . --project-name nagaw --org sn.nagaw --platforms android,ios
rm -f test/widget_test.dart   # fichier d'exemple ajouté par flutter create

# 2. Dépendances, vérifications, tests
flutter pub get
flutter analyze
flutter test

# 3. Lancer
flutter run
```

### API

Par défaut, l'app parle à `https://nagaw-api.vercel.app` (connexion par numéro + code à 4 chiffres, `POST /api/v1/auth/phone/sign-in`).
Pour une autre adresse : `--dart-define=NAGAW_API_URL=https://…`.

> ⚠️ Cette API utilise la base Supabase unique du projet : une vente faite depuis l'app est une vraie vente.
> Tester avec un compte et une boutique de test.

### Mode démo (sans réseau)

`flutter run --dart-define=NAGAW_DEMO=true` — bandeau « DÉMO », numéro **77 000 00 00**, code **1357**.
Codes-barres de démo : `2000000000015` (riz), `2000000000022` (huile), `2000000000039` (sucre), `2000000000046` (lait).

### APK

Chaque push lance `.github/workflows/build-apk.yml` : analyse, tests, puis les APK dans les artefacts du run :

| Fichier | Pour |
|---|---|
| `nagaw-api-arm64.apk` | Presque tous les téléphones Android récents (à essayer en premier) |
| `nagaw-api-armv7.apk` | Téléphones anciens ou très bas de gamme, si le premier refuse de s'installer |
| `nagaw-demo-*.apk` | Même chose en mode démo |

Un APK par processeur (`--split-per-abi`) pèse 2 à 3 fois moins que l'APK universel : mieux pour une installation en 3G.
Ils sont signés avec la clé de debug : pour des tests, pas pour le Play Store. Le code est obfusqué ; les symboles
(artefact `nagaw-symbols-*`) servent à lire une erreur avec `flutter symbolize`.

### Réglages plateforme après `flutter create`

**Android** — `android/app/build.gradle(.kts)` : `minSdk = 21` (requis par `mobile_scanner`).
La permission caméra est ajoutée par le plugin.

**iOS** — `ios/Runner/Info.plist` :

```xml
<key>NSCameraUsageDescription</key>
<string>La caméra sert à scanner les codes-barres des produits.</string>
<key>LSApplicationQueriesSchemes</key>
<array><string>whatsapp</string><string>https</string></array>
```

Et dans `ios/Podfile` : `platform :ios, '12.0'` (ou plus).

## Architecture

```
lib/
  main.dart, app.dart        Point d'entrée, thème, injection (AppScope)
  core/theme/                Couleurs, typographies, rayons (tokens de la maquette)
  core/motion/               Durées, courbes, FadeUp (cascade), PressScale (retour au toucher)
  core/format/               Montants en F CFA
  domain/                    Modèles, règles code-barres, contrats de repositories
  data/demo/                 Implémentations en mémoire (à remplacer par l'API)
  ui/brand/                  Logo animé, icônes africaines sur mesure, motifs, illustration
  ui/widgets/                Boutons partagés
  features/auth|home|sale    Écrans et contrôleurs
```

- **Pas de paquet de gestion d'état** : `InheritedWidget` + `ChangeNotifier`, suffisant à cette taille.
- **Brancher l'API** : implémenter `AuthRepository`, `CatalogRepository`, `SalesRepository`
  (`lib/domain/repositories.dart`) et les passer à `NagawApp(auth: …, catalog: …, sales: …)`. Aucun écran à modifier.
- **5 dépendances** : `flutter_svg`, `mobile_scanner` (^5), `url_launcher`, `http`, `shared_preferences`.
- **API** : `lib/data/api/` (client, repositories). Jetons en mémoire seulement ; seul le numéro est gardé sur l'appareil.

## Identité visuelle

| Couleur | Code | Usage |
|---|---|---|
| Indigo électrique | `#4B3FE0` | Marque, sélection |
| Mangue | `#FF7A1A` | Action principale (texte nuit dessus) |
| Menthe | `#12B886` | Validé, hausse |
| Nuit | `#14122B` | Texte, cartes fortes |
| Nuage | `#F5F4FA` | Fond |

Polices embarquées (licence OFL, aucun téléchargement) : **Bricolage Grotesque** (titres, montants) et **Inter** (texte).
Icônes dessinées sur mesure : case (accueil), panier tressé (vendre), sac (stock), baobab (rapports), cauri (crédits).

## Pensé pour le terrain

- Polices, icônes et illustration embarquées et vectorielles : rien à télécharger, rapide en 3G.
- Toutes les animations s'arrêtent si le téléphone demande moins de mouvement (accessibilité).
- Zones tactiles ≥ 44 px, actions en bas de l'écran (pouce), portrait uniquement.
- Contrastes vérifiés : texte nuit sur mangue et menthe, blanc seulement sur indigo et nuit.

## Prochaines étapes

1. Choix de la boutique quand le compte en a plusieurs (aujourd'hui : la première active).
2. Écrans Stock, Rapports, Crédits clients (raccourcis déjà présents).
3. QR marchand Wave / Orange Money et confirmation automatique du paiement.
4. Impression Bluetooth du ticket (ADR-022).
5. CI : `flutter analyze` + `flutter test` sur chaque PR.
