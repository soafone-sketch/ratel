<p align="center">
  <img src="branding/logo.png" width="140" alt="Logo de RATEL : une tête de ratel stylisée">
</p>

<h1 align="center">RATEL</h1>

<p align="center"><b>Français</b> · <a href="README.en.md">English</a></p>

<p align="center">
  Jellyfin, Navidrome et IPTV dans une seule application,<br>
  pour Android, Android TV, Windows et Linux.
</p>

<p align="center">
  <a href="https://github.com/soafone-sketch/ratel/releases/latest"><b>Télécharger la dernière version</b></a>
</p>

![Accueil : Jellyfin, Navidrome ou Xtream](docs/captures/accueil.jpg)

## Aperçu

### Six thèmes, en clair ou sombre

| RATEL | Tron |
|---|---|
| ![Thème RATEL](docs/captures/theme-ratel.jpg) | ![Thème Tron](docs/captures/theme-tron.jpg) |
| **Mint** | **Ubuntu** |
| ![Thème Mint](docs/captures/theme-mint.jpg) | ![Thème Ubuntu](docs/captures/theme-ubuntu.jpg) |
| **Windows** (clair) | **Apple** (clair) |
| ![Thème Windows](docs/captures/theme-windows.jpg) | ![Thème Apple](docs/captures/theme-apple.jpg) |

### Musique : visualiseur et égaliseur en surimpression

![Spectre de la musique et égaliseur dix bandes](docs/captures/egaliseur.jpg)

### Jellyfin : filtres et alphabet

![Bibliothèque de films avec filtres et alphabet à droite](docs/captures/filtres.jpg)

### TV en direct

![Liste des chaînes et lecture](docs/captures/direct.jpg)

L'écran **Programme** montre ce qui passe maintenant et ensuite :

![Grille des programmes des chaînes favorites](docs/captures/programme.jpg)

Sur ordinateur, les autres chaînes de la catégorie apparaissent quand la souris
va au bord droit :

![Menu des chaînes par-dessus la vidéo](docs/captures/menu-chaines.jpg)

### En sept langues

![Accueil en arabe, chinois et allemand](docs/captures/langues.jpg)

### Sur téléphone

![Accueil, albums Navidrome et lecture en cours](docs/captures/telephone.jpg)

*Captures faites avec un serveur de démonstration : titres et pochettes sont inventés.*

## Fonctions

**Partout**

- Choix du service au lancement, puis passage de l'un à l'autre par une barre
- Mises à jour automatiques, sans perdre ses réglages
- Français, anglais, allemand, arabe, chinois simplifié, espagnol et italien
- Six thèmes, en clair, sombre ou automatique (icône des réglages)
- Égaliseur dix bandes en surimpression, avec préréglages
- Télécommande sur Android TV, manette de type Xbox sur Windows et Linux

**Jellyfin**

- Bibliothèques, reprise de lecture, épisode suivant automatique
- Recherche générale ou dans une bibliothèque, filtres (type, genre, années, déjà vus, favoris) et tri
- Alphabet à droite pour aller directement à une lettre
- Choix de la piste audio et des sous-titres

**Navidrome**

- Albums, artistes, recherche, lecture aléatoire
- Favoris, création et modification de playlists
- Visualiseur de musique : barres, onde ou cercle
- Lecture en arrière-plan sur Android, volume réglable sur ordinateur

**Xtream et playlists**

- Comptes Xtream, playlists M3U/M3U8 et XSPF, par adresse ou fichier
- Direct, films et séries, groupes, recherche et favoris
- Écran Programme : ce qui passe maintenant et les 24 heures suivantes, pour les favoris, toutes les chaînes ou un groupe
- Programme en cours sous le nom de chaque chaîne (guide XMLTV de la source, ou guide Xtream)
- Réserve réglable contre les coupures, et reconnexion automatique quand un direct coupe
- Autres chaînes de la catégorie par-dessus la vidéo : approchez la souris du bord droit, ou touche L

RATEL ne fournit aucune chaîne ni aucun contenu : il lit vos serveurs et vos playlists.

## Installation

Les fichiers sont sur la page [Releases](https://github.com/soafone-sketch/ratel/releases/latest).

### Android et Android TV

Android 7.0 ou plus récent.

1. Téléchargez `ratel-android.apk` sur l'appareil.
2. Ouvrez le fichier et autorisez l'installation depuis cette source.

Sur Android TV, transférez le fichier avec une clé USB ou une application d'envoi de fichiers.

Une version antérieure à 0.8.0 doit être désinstallée avant : sa signature était différente. C'est la dernière fois.

### Windows

Windows 10 ou plus récent, 64 bits.

1. Téléchargez `ratel-windows.zip` et décompressez-le entièrement.
2. Lancez `ratel.exe` dans le dossier `RATEL`.

L'application n'est pas signée : si SmartScreen s'affiche, choisissez « Informations complémentaires », puis « Exécuter quand même ».

### Linux

Distribution 64 bits récente, avec libmpv 2 : Ubuntu 24.04, Debian 13, Fedora 40, Arch ou plus récent.

1. Installez mpv :

   ```sh
   sudo apt install mpv                # Ubuntu, Debian, Mint
   sudo dnf install mpv-libs           # Fedora
   sudo pacman -S mpv                  # Arch, Manjaro
   ```

2. Téléchargez `ratel-linux.tar.gz`, puis :

   ```sh
   tar -xzf ratel-linux.tar.gz
   ./ratel/install.sh
   ```

RATEL apparaît dans le menu des applications. Pour l'essayer sans l'installer, lancez `./ratel/ratel`. Pour le retirer : `./ratel/install.sh --uninstall`.

Le chinois et l'arabe demandent des polices pour ces écritures, comme Noto.

**Vidéos saccadées ?** La carte graphique doit pouvoir décoder la vidéo. Installez `vainfo` (`sudo apt install vainfo`) et lancez-le : des lignes `VAProfileH264` et `VAProfileHEVC` doivent apparaître. Sinon, il manque le pilote : `intel-media-va-driver` ou `i965-va-driver` pour Intel, `mesa-va-drivers` pour AMD, le pilote propriétaire pour NVIDIA.

## Mises à jour

RATEL cherche une nouvelle version à chaque démarrage et l'annonce en bas de l'écran. **Mettre à jour** la télécharge depuis GitHub, vérifie le fichier et l'installe.

![Annonce d'une nouvelle version en bas de l'accueil](docs/captures/mise-a-jour.jpg)

- **Windows et Linux** : RATEL redémarre seul.
- **Android** : confirmez l'installation, puis rouvrez RATEL. La première fois, Android demande d'autoriser RATEL à installer des applications.

Comptes, serveurs, favoris et réglages sont conservés. La vérification au démarrage se désactive dans les réglages.

## Manette (Windows et Linux)

| Commande | Action |
|---|---|
| Croix ou stick gauche | Se déplacer |
| A / B | Valider / revenir |
| LB / RB | Service précédent / suivant |
| LT / RT | Titre ou chaîne précédent / suivant |
| X ou Menu | Lecture / pause |
| Y | Favori |
| Stick droit | Volume (vertical), avancer ou reculer (horizontal) |
| Clic du stick gauche | Égaliseur |
| Affichage | Accueil |

Ces actions se changent dans **Réglages > Attribution des boutons** : choisissez un bouton dans la liste, ou laissez RATEL le détecter en appuyant dessus.

![Page d'attribution des boutons de la manette](docs/captures/manette.jpg)

La saisie de texte demande un clavier.

## Vos données

Comptes et réglages restent sur l'appareil, sans chiffrement. Pour Jellyfin et Navidrome, seul un jeton de connexion est gardé, jamais le mot de passe. Les identifiants Xtream et les adresses de playlists sont gardés tels quels.

Le visualiseur télécharge le titre une seconde fois, en qualité réduite si le serveur sait convertir. À éviter avec un forfait mobile limité.

## Du lecteur IPTV à RATEL

1. **Astroncia IPTV** : le lecteur IPTV d'origine, pour Linux, écrit en Python et Qt.
2. **yuki-iptv** (2023) : sa suite, par yuki-chan-nya, avec guide TV, replay et enregistrement. Ce dépôt est issu de la version 0.0.5, par le fork de [playmepe](https://github.com/playmepe/yuki-iptv).
3. **Réécriture en Flutter** (décembre 2026) : l'ancienne interface ne pouvait pas fonctionner sur Android. Les lecteurs de playlists M3U et XSPF ont été portés, et des tests vérifient que les M3U donnent le même résultat qu'avant.
4. **Jellyfin et Navidrome** : le lecteur IPTV devient un lecteur pour tous vos médias.
5. **RATEL** : un nouveau nom pour un projet qui n'est plus seulement un lecteur IPTV. Le ratel est un petit animal réputé ne reculer devant rien.

L'ancien code Python reste dans l'[historique Git](https://github.com/soafone-sketch/ratel/tree/8fea2f14a46f8cc0b915bafa7e8d2eb08effd963). Le détail des versions est dans [CHANGELOG.md](CHANGELOG.md).

**Pas encore repris de yuki-iptv :** replay, enregistrement, réglages d'image par chaîne, éditeur de playlists.

## Traduire

RATEL suit la langue de l'appareil, et l'anglais si elle n'est pas traduite. Elle se change dans **Réglages > Langue**.

Chaque langue est un fichier de [`lib/l10n`](lib/l10n) : `app_fr.arb` pour le français, `app_de.arb` pour l'allemand, etc.

- **Corriger un texte** : modifiez-le dans le fichier de la langue.
- **Ajouter une langue** : copiez `app_en.arb` sous le code de la langue (`app_pt.arb`, par exemple), changez `@@locale` et `languageName`, puis traduisez. Elle apparaît seule dans les réglages.

Gardez les mots entre accolades, comme `{name}`. Les tests signalent les textes oubliés.

Le vocabulaire suit celui des traductions de [Jellyfin](https://github.com/jellyfin/jellyfin-web), [Navidrome](https://github.com/navidrome/navidrome) et [Finamp](https://github.com/jmshrv/finamp), pour retrouver les mêmes mots que sur vos serveurs. Les textes n'ont pas été relus par des personnes de langue maternelle : les corrections sont bienvenues.

## Compiler

Il faut [Flutter](https://docs.flutter.dev/get-started/install) (version stable) et Python 3. Les dossiers propres à chaque système sont générés, par exemple pour Linux :

```sh
flutter create --org fr.soafone --project-name ratel --platforms=linux .
python3 packaging/prepare.py linux
flutter run -d linux
```

Remplacez `linux` par `android` ou `windows` selon le cas. Les tests se lancent avec `flutter test`.

Pour publier une version : mettez à jour `pubspec.yaml` et `CHANGELOG.md`, puis lancez le workflow **RATEL** depuis l'onglet Actions en cochant la publication. La version est aussi dans `lib/version.dart`.

L'APK est signé avec le secret `ANDROID_KEY` du dépôt, au format `mot de passe:fichier PKCS12 en base64` (alias `ratel`). Gardez une copie de cette clé : sans elle, les appareils refuseraient les versions suivantes.

## Licence

RATEL est distribué sous licence [GPL-3.0 ou ultérieure](COPYING), comme yuki-iptv.

- Copyright 2021-2022 Astroncia
- Copyright 2023 yuki-chan-nya
- Copyright 2026 contributeurs RATEL

Les mentions d'origine et les licences des polices (Inter, Rajdhani, Ubuntu) sont dans [`licenses/`](licenses).

Les thèmes s'inspirent de styles connus. RATEL n'est lié ni à Disney, Linux Mint, Canonical, Microsoft ou Apple, ni à Jellyfin ou Navidrome.
