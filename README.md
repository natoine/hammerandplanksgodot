# Hammer and Planks

Un vertical shooter de pirates que l'on pilote avec son corps, sur PC. Le joueur s'installe face à sa webcam et se penche pour diriger son bateau.

> **État du projet : rien n'est jouable.** Le dépôt ne contient que de la documentation. Il n'y a encore ni projet Godot, ni code, ni asset. La prochaine étape consiste à [lever les risques techniques](#feuille-de-route).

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

## Décisions

**Validées**

- Moteur Godot, sur PC uniquement, avec une sortie sur Steam comme objectif.
- Pilotage par le corps avec InstantHMR.
- Contenu et assets repris surtout du jeu Unity.

**Proposées**, à revoir si un test les contredit. Aucune n'a encore été testée.

| Sujet | Proposition |
|---|---|
| Moteur | Godot 4.8, jeu 2D avec sprites pré-rendus depuis les modèles 3D |
| Langages | GDScript pour la logique, C++ (GDExtension) pour la webcam et l'inférence |
| Webcam | SDL3. Le `CameraServer` de Godot 4.8 ne fonctionne pas sous Windows. |
| Inférence | ONNX Runtime, sur GPU avec le plugin WebGPU, sinon sur processeur |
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

Cette version, la seule de la génération actuelle sans restriction non commerciale, est aussi moins précise : 72,2 mm d'erreur sur le jeu de test EMDB-1 (PA-MPJPE), contre 48,8 mm pour `medium`. Elle n'a pas été essayée sur un joueur assis et cadré en buste, qui est notre cas d'usage. C'est le premier risque à lever. Si elle ne convient pas, le plan B est de la réentraîner sur ce cadrage.

## Feuille de route

| Étape | Contenu | Terminée quand |
|---|---|---|
| **1. Documents** (en cours) | README, règles de travail, `.gitignore` | Les documents sont relus |
| **2. Risques** | Projet Godot et extension C++, webcam et pose affichées dans le jeu, comparaison des modèles | L'inclinaison est stable, avec au moins 20 poses/s et 60 images/s, y compris sous Windows |
| **3. Assets** | Rendu des ennemis, bonus, récifs et animaux ; inventaire `ASSETS.md` | Tout s'affiche à la bonne échelle dans une scène Godot |
| **4. Base jouable** | Mer, bateau, sillage, trois modes de pilotage, calibration, retour caméra, textes fr/en | Le rendu et le pilotage valent ceux de la version Kotlin 0.13.0, et les tests portés passent |
| **5. Niveau 1** | Tir, dégâts, bonus, ennemis, dialogues, récifs, boss, victoire et défaite | 5 à 10 personnes le finissent avec leur corps et veulent rejouer. On décide alors de continuer ou non. |
| **6. Survie et démo** | Vagues, score, menus, difficulté, amplitude des gestes, pauses contre la fatigue | Une démo Steam est possible |
| **7. Contenu complet** | Nouveaux niveaux, équipage, issues non violentes, sauvegarde, musique | À définir |
| **8. Steam** | Succès, sauvegarde cloud, tests sur des PC et webcams variés, page de vente | Le jeu est sorti |

## Assets et licences

**Ce dépôt n'a pas encore de licence.** Sans autorisation de NaturalPad, son contenu n'est donc pas réutilisable.

| Élément | Licence ou statut |
|---|---|
| Code d'InstantHMR | Apache 2.0, sauf les parties dérivées de SAM 3D Body, sous licence SAM de Meta |
| `medium-commercial` et `mhr-body` | Licence SAM : vente permise sous conditions, copie de la licence à joindre au jeu. Validation par un juriste à prévoir. |
| `nano`, `tiny`, `small` et `medium` | Usage non commercial seulement, à cause de leurs images d'entraînement. **À ne pas livrer avec le jeu.** |
| Assets du jeu Unity | Réutilisation confirmée par NaturalPad, sauf pour les éléments ci-dessous |
| Polices Pirata One et Nunito | SIL Open Font License |

Certains éléments de l'ancien jeu **ne doivent pas être publiés en l'état** :

- le portrait `portrait_00.jpg`, trop proche du Captain Igloo, à remplacer ;
- les polices d'origine, dont certaines appartiennent à Microsoft ;
- `lightning_00.mp3` (Steve Zuranski, szworld.net) et `Main_Theme1.mp3` (auteur inconnu), dont les droits restent à vérifier ;
- les images contenant du texte, à refaire pour permettre la traduction.

## Contribuer

Les commandes d'installation, de lancement et de test seront ajoutées ici dès qu'elles existeront. Les règles de travail et les pièges connus sont dans [CLAUDE.md](CLAUDE.md), et l'historique dans [CHANGELOG.md](CHANGELOG.md).
