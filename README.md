# Hammer and Planks

Un vertical shooter de pirates que l'on pilote avec son corps, sur PC. Le joueur s'installe face à sa webcam et se penche pour diriger son bateau.

> **État du projet : le bateau se pilote, mais il n'y a pas encore de niveau.** La version 0.3.0 permet de diriger le bateau sur la mer animée, au clavier, à la manette ou en se penchant devant la webcam. Il n'y a ni ennemi, ni tir, ni récif. Voir les [mesures](#mesures) et la [feuille de route](#feuille-de-route).

## Vision

Le bateau avance sur une mer qui défile verticalement. Le joueur esquive les récifs, affronte des navires ennemis et ramasse des bonus. Un modèle d'estimation de pose, [InstantHMR](https://github.com/Naturalpad-studio/InstantHMR), suit son corps avec une webcam ordinaire, sans capteur de profondeur.

- **Se pencher sur les côtés** dirige le bateau, **se pencher vers l'avant** l'accélère. Le tir et la visée sont automatiques.
- **La manette et le clavier** permettent aussi de jouer, sans webcam.
- **Les images de la webcam restent sur le PC** : l'analyse se fait en local.

À terme, le jeu parlera surtout de la constitution d'un équipage. La plupart des rencontres auront une issue non violente, sur une ambiance reggae dub. Ces éléments viendront après le portage du niveau 1 et du mode Survie.

### D'où vient le projet

Le jeu est développé par NaturalPad. Cette version s'appuie sur deux projets antérieurs, dont les noms ne diffèrent que par la casse :

| Dépôt | Contenu | Ce que l'on en reprend |
|---|---|---|
| `Naturalpad-studio/HammerAndPlanks` | Jeu d'origine, Unity 5.6.3. Son build ne fonctionne plus. | Niveaux, ennemis, réglages, dialogues, modèles 3D, textures, sons |
| `natoine/hammerAndPlanks` | Version Kotlin/libGDX 0.13.0 : un écran où le bateau se pilote, sans combat | Pilotage par le corps, rendu de la mer et de l'écume, sprites du bateau |

## Piloter le bateau

| Touche | Effet |
|---|---|
| Flèches gauche et droite | Diriger le bateau, en mode clavier |
| Stick gauche | Diriger le bateau, en mode manette |
| Tab, ou clic sur le badge en bas à gauche | Passer du clavier à la manette, puis à la caméra. Le choix est sauvegardé. |
| R | En mode caméra, refaire la mesure de la posture droite |
| Échap | Quitter |

En mode caméra, se tenir droit au démarrage : le jeu mesure la posture neutre sur 10 images. Le bateau réagit ensuite au-delà de 3° d'inclinaison, et à fond à 20°. La webcam ne s'allume que dans ce mode.

Par défaut, le bateau a de l'élan : il accélère tant que l'on pousse, puis glisse et revient au centre quand on relâche. Il reste dans un couloir central, large comme la hauteur de l'écran.

## Combattre

Les canons tirent seuls, des deux côtés, sur l'ennemi le plus proche du travers. Ils ne tirent pas droit devant : il faut se décaler pour viser, et bouger pour esquiver.

| Élément | Effet |
|---|---|
| Skiff | Tire des boulets cerclés d'orange, 10 points de coque chacun. |
| Sous-marin | Se devine sous l'eau, où il est intouchable. En surface, il crache des flammes. |
| Kamikaze | Fonce sur le bateau et explose : 30 points de coque. |
| Planches | Réparent 5 points de coque. |
| Tonneaux | Donnent des points, comme les planches. |

Les vagues s'enchaînent et grossissent jusqu'à la défaite. Le temps de jeu s'affiche sous le score et ne compte que le combat. Espace ou le bouton Start mettent en pause et reprennent ; avec le corps, la reprise attend 3 secondes, le temps de se replacer. Après une défaite, Entrée, Espace ou le bouton A relancent la partie ; avec le corps, elle repart seule au bout de 10 secondes. Avec le corps aussi, le combat attend que la posture droite soit mesurée.

## Décisions

**Validées**

- Moteur Godot, sur PC uniquement, avec une sortie sur Steam comme objectif.
- Pilotage par le corps avec InstantHMR.
- Contenu et assets repris surtout du jeu Unity.

**Proposées**, à revoir si un test les contredit.

| Sujet | Proposition |
|---|---|
| Moteur | Godot 4.8, jeu 2D avec sprites pré-rendus depuis les modèles 3D, en vue 3/4 ; 32 orientations pour ce qui tourne |
| Langages | GDScript pour la logique, C++ (GDExtension) pour la webcam et l'inférence |
| Webcam | SDL3. Le `CameraServer` de Godot 4.8 ne fonctionne pas sous Windows. |
| Inférence | ONNX Runtime, sur la carte graphique par défaut, avec le plugin WebGPU : sur le portable, le délai est deux fois plus court et le jeu reste aussi fluide. Retour automatique au processeur si la carte ne démarre pas. À vérifier sur des puces graphiques intégrées. |
| Systèmes | Windows d'abord, Linux pour le développement |
| Affichage | Paysage 16:9, avec un couloir de jeu central |

## Architecture prévue

```
 Extension C++, threads séparés                       Godot, GDScript

 webcam ──► InstantHMR ──► dernière pose ──► gestes ──┐
 (SDL3)    (ONNX Runtime)                             │
                                       manette ───────┼──► entrée commune ──► jeu
                                       clavier ───────┘
```

Deux principes structurent le code :

1. **Le rendu n'attend jamais le modèle.** La capture et l'inférence tournent sur leurs propres threads. Le jeu lit la dernière pose disponible. Les objectifs sont de 60 images/s pour le jeu et d'au moins 20 poses/s.
2. **Le jeu ignore le périphérique utilisé.** Le corps, la manette et le clavier produisent la même entrée. Tout peut donc être développé et testé sans webcam.

### Modèle de pose

InstantHMR estime une pose 3D à partir d'une seule image. Le jeu utilisera deux fichiers, [publiés sur Hugging Face](https://huggingface.co/momolesang/InstantHMR) et absents de ce dépôt :

- `instanthmr-medium-commercial.onnx` (129 Mo), ou l'une de ses variantes `-fit1` et `-fit2` (83 Mo), calcule les paramètres de la pose ;
- `mhr-body.onnx` (13 Mo) en déduit les points 3D du corps.

`medium-commercial` est la seule version de la génération actuelle sans restriction non commerciale. Elle est moins précise que `medium` sur le jeu de test EMDB-1 (72,2 mm d'erreur PA-MPJPE, contre 48,8 mm). Pour notre usage, l'inclinaison d'une personne assise en buste, elle fait pourtant mieux que l'ancien modèle de la version Kotlin. Les variantes `-fit1` et `-fit2` n'apportent pas de gain net et leur angle 3D devient bruité sur GPU : nous ne les utilisons pas.

### Mesures

PC de développement : Linux, Ryzen 7 9700X, RTX 5070. Modèle `medium-commercial`, webcam USB en 640×480, version exportée du jeu, synchronisation verticale active.

| Calcul de la pose | Durée par pose | Délai de la caméra au jeu (médiane) | Jeu |
|---|---|---|---|
| Processeur, 4 threads | 18 ms | 29 ms | 60 images/s |
| RTX 5070, WebGPU | 14 ms | 24 ms | 60 images/s |

Sur ce PC, la pose plafonne à **18 Hz**, sous l'objectif de 20 Hz, parce que la webcam ne livrait que 18 images/s au lieu des 30 annoncées. Un autre logiciel obtient la même cadence. La cause probable est le manque de lumière le soir du test, à confirmer en plein jour.

PC portable : Windows, Dell G15 5530, Core i5-13450HX, RTX 3050 6 Go, sur secteur. Même modèle, jeu 0.3.0 exporté, webcam en 640×480 à 30 images/s :

| Calcul de la pose | Durée par pose | Cadence | Délai de la caméra au jeu (médiane) | Jeu |
|---|---|---|---|---|
| Processeur, 4 threads | 42 ms | 24,0 Hz | 63 ms | 120 images/s |
| GPU, WebGPU | 25 ms | 30,9 Hz | 30 ms | 120 images/s |

L'écran de contrôle de la version 0.1.1 donnait presque les mêmes résultats : 47 ms et 21,1 Hz sur processeur, 24 ms et 30,7 Hz sur GPU. La version 0.1.0 était plus lente sur GPU (37 ms, 29,4 Hz), sans cause connue. WebGPU choisit seul la puce graphique : on ne sait pas laquelle a servi sur ce portable.

Inclinaison des épaules, sans filtre, sur trois vidéos de personnes assises en buste. Pour le suivi, l'image est tournée d'un angle connu, jusqu'à 20° de chaque côté :

| Modèle | Tremblement | Part de l'angle restituée (idéal : 1) | Erreur sur l'angle |
|---|---|---|---|
| Ancien `instanthmr.onnx` | 0,07 à 0,19° | 0,53 à 0,72 | 4,3 à 9,8° |
| `medium-commercial` | 0,10 à 0,14° | 0,90 à 0,92 | 1,3 à 1,6° |

Tourner l'image n'imite pas un corps qui se penche : un essai avec plusieurs joueurs reste nécessaire. Le premier, sur le PC de développement, est concluant : le point suit le buste sans trembler visiblement.

Rendu du jeu 0.3.0 sans webcam, sur le PC de développement, en 1200×720, version exportée, sans synchronisation verticale : 0,6 ms par image, dont 0,1 ms sur la RTX 5070. Pendant un combat, avec la 0.4.0 en 1280×720 : 0,8 ms, dont 0,1 ms sur la RTX 5070.

## Feuille de route

| Étape | Contenu | Terminée quand |
|---|---|---|
| **1. Documents** (faite) | README, règles de travail, `.gitignore` | Les documents sont relus |
| **2. Risques** (faite) | Projet Godot et extension C++, webcam et pose affichées dans le jeu, comparaison des modèles | L'inclinaison est stable, avec au moins 20 poses/s et 60 images/s, y compris sous Windows |
| **3. Assets** (faite) | Rendu des ennemis, bonus, récifs et animaux ; inventaire `ASSETS.md` | Tout s'affiche à la bonne échelle dans une scène Godot |
| **4. Base jouable** (faite, manette non essayée) | Mer, bateau, sillage, trois modes de pilotage, calibration, retour caméra, textes fr/en | Le rendu et le pilotage valent ceux de la version Kotlin 0.13.0, et les tests portés passent |
| **5. Niveau 1** (en cours : 0.4.0 combat et 0.5.0 pause à valider, puis 0.6.0 parcours et 0.7.0 histoire) | Tir, dégâts, bonus, ennemis, dialogues, récifs, arrivée du boss, victoire et défaite | 5 à 10 personnes le finissent avec leur corps et veulent rejouer. On décide alors de continuer ou non. |
| **6. Survie et démo** | Vagues, score, menus, difficulté, amplitude des gestes, pauses contre la fatigue | Une démo Steam est possible |
| **7. Contenu complet** | Nouveaux niveaux, équipage, issues non violentes, sauvegarde, musique | À définir |
| **8. Steam** | Succès, sauvegarde cloud, tests sur des PC et webcams variés, page de vente | Le jeu est sorti |

## Assets et licences

L'inventaire détaillé est dans [ASSETS.md](ASSETS.md).

**Ce dépôt n'a pas encore de licence.** Sans autorisation de NaturalPad, son contenu n'est donc pas réutilisable.

| Élément | Licence ou statut |
|---|---|
| Code d'InstantHMR | Apache 2.0, sauf les parties dérivées de SAM 3D Body, sous licence SAM de Meta |
| `medium-commercial` et `mhr-body` | Licence SAM : vente permise sous conditions, copie de la licence à joindre au jeu. Validation par un juriste à prévoir. |
| `nano`, `tiny`, `small` et `medium` | Usage non commercial seulement, à cause de leurs images d'entraînement. **À ne pas livrer avec le jeu.** |
| Assets du jeu Unity | Réutilisation confirmée par NaturalPad, sauf pour les éléments ci-dessous |
| Polices Pirata One et Nunito | SIL Open Font License |
| Pictos Material Icons | Apache 2.0 |
| Bruit du shader de la mer (webgl-noise) | MIT |

Certains éléments de l'ancien jeu **ne doivent pas être publiés en l'état** :

- le portrait `portrait_00.jpg`, trop proche du Captain Igloo, à remplacer ;
- les polices d'origine, dont certaines appartiennent à Microsoft ;
- `lightning_00.mp3` (Steve Zuranski, szworld.net) et `Main_Theme1.mp3` (auteur inconnu), dont les droits restent à vérifier ;
- les images contenant du texte, à refaire pour permettre la traduction.

## Installer, lancer et tester

Prérequis, sous Linux x86-64 : Python 3.14 avec `venv`, `g++`, `make` et `git`. Tout le reste, Godot compris, est téléchargé dans le dossier du projet avec vérification SHA-256. Compter 4 Go d'espace disque, en comptant les outils pour Windows.

```bash
python3 -m venv .venv && .venv/bin/pip install -r scripts/requirements.txt
python3 scripts/fetch.py                  # Godot, bibliothèques et modèles
.venv/bin/python scripts/build.py         # extension C++
.venv/bin/python scripts/test.py          # tous les tests ; importe aussi le projet Godot

GODOT=third_party/godot/Godot_v4.8-stable_linux.x86_64
$GODOT --path game                                    # le jeu
$GODOT --path game -- --mode=motion --cpu             # corps, pose calculée sur le processeur
$GODOT --path game -- --mode=motion --bench=10        # mesures du jeu sur 10 s, puis quitte (allume la webcam)
$GODOT --path game -- --mode=keyboard --bench=10      # mesures sans webcam
$GODOT --path game -- --diagnostics                   # écran de contrôle : squelette et cadences (allume la webcam)
$GODOT --path game --editor                           # éditeur
```

Options du jeu, après `--`. Elles valent pour un seul lancement :

| Option | Valeurs |
|---|---|
| `--mode=` | `keyboard`, `gamepad`, `motion` |
| `--control=` | `momentum` (élan, par défaut), ou les modes de l'ancien jeu : `position`, `velocity`, `force` |
| `--speed=` | Vitesse du bateau, de 0 à 1 |
| `--tilt=` | `shoulders` (buste, par défaut) ou `head` (tête) |
| `--gpu` (par défaut) ou `--cpu`, `--threads=N`, `--camera=N`, `--bench=SECONDES` | Aussi acceptées par l'écran de contrôle |

**Voir les sprites**, sans webcam :

```bash
$GODOT --path game -- --gallery
```

**Refaire les sprites.** Il faut Blender 5 et les dépôts `HammerAndPlanks` et `hammerAndPlanks` à côté de celui-ci. Compter environ 2 minutes :

```bash
.venv/bin/python assets-src/build_sprites.py                 # tout
.venv/bin/python assets-src/build_sprites.py --only skiff    # un seul modèle
```

**Refaire les bruitages** : `.venv/bin/python assets-src/build_sounds.py`.

**Exporter.** Les archives sont créées dans `build/export/`, avec les modèles et les licences :

```bash
python3 scripts/fetch.py dev models windows     # outils d'export, environ 1,6 Go à télécharger
.venv/bin/python scripts/export.py windows      # ou linux
```

**Essayer sous Windows.** Installer le [redistribuable Visual C++ x64](https://aka.ms/vs/17/release/vc_redist.x64.exe), décompresser l'archive et lancer `HammerAndPlanks.exe`. `mesures.bat` enregistre les performances dans deux fichiers texte.

**Comparer les modèles** sur ses propres vidéos. Le dossier `recordings/` est ignoré par git :

```bash
python3 scripts/fetch.py compare
mkdir -p recordings
ffmpeg -f v4l2 -framerate 30 -video_size 640x480 -i /dev/video0 -t 30 recordings/joueur.mkv
.venv/bin/python scripts/compare_models.py recordings/joueur.mkv
```

### Organisation

```
extension/     extension C++ : webcam (SDL3), inférence (ONNX Runtime), classe PoseTracker pour Godot
game/          projet Godot : play/ (écran de jeu), input/ (clavier, manette, options), pose/ (pilotage par le corps,
               halo), boat/ (mouvement), combat/ (règles et affichage du combat), audio/ (bruitages), sea/ (mer), fx/ (écume), sprites/ (catalogue), diagnostics/ (écran de contrôle,
               mesures), gallery/ (galerie), assets/, i18n/, tests/. main.gd choisit l'écran au lancement.
assets-src/    fabrication des sprites (catalogue des modèles, rendu Blender, assemblage) et des bruitages, tests
scripts/       téléchargement, compilation, export, tests, comparaison des modèles
third_party/, models/, build/   générés, non versionnés
```

Les règles de travail et les pièges connus sont dans [CLAUDE.md](CLAUDE.md), et l'historique dans [CHANGELOG.md](CHANGELOG.md).
