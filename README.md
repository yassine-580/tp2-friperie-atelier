# Friperie Atelier — Intelligent E-Commerce

Application de vente de vêtements de seconde main, développée dans le cadre du TP2 MIAGE–EMSI. Le projet associe Flutter Web, une API REST Python, une classification d'images KNN et un tableau de bord Business Intelligence.

## Fonctionnalités

| Espace client | Espace vendeur |
| --- | --- |
| Inscription, connexion, profil | Publication et modification des articles |
| Catalogue, recherche, filtres, tri | Classification automatique des vêtements |
| Favoris, tailles et panier | Gestion des stocks |
| Paiement simulé et commandes | Gestion des commandes et de leurs statuts |
| Historique et suivi des achats | Indicateurs BI, graphiques et export CSV |

## Architecture

```mermaid
flowchart TD
    C[Espace client] --> F[Flutter Web / Dart / Provider]
    V[Espace vendeur] --> F
    F -->|HTTP / JSON / Bearer| A[API REST Python]
    A --> D[(SQLite)]
    A --> K[Classification KNN]
    D --> B[Agregations SQL / BI]
    B --> A
```

## Technologies

- Flutter, Dart, Provider, Material UI et CustomPainter.
- Python et bibliothèque standard : serveur HTTP, SQLite et logique métier.
- KNN pour la classification des images ; SQL pour les indicateurs décisionnels.

## Installation reproductible

Prérequis : Flutter 3.50 (Dart 3.13 ou supérieur, inférieur à 4), Python 3.11 ou supérieur avec SQLite 3.35 ou supérieur, Git et Chrome. La configuration a été testée sur Windows avec Chrome ; les autres plateformes Flutter ne sont pas validées.

```bash
git clone https://github.com/yassine-580/tp2-friperie-atelier.git
cd tp2-friperie-atelier
flutter pub get
```

### Initialiser le catalogue de démonstration

Depuis la racine, sur une nouvelle installation :

```bash
python -c "import sys; sys.path.insert(0, 'server'); import app; app.setup(demo=True)"
python server/seed_products.py
python server/restore_catalogue_images.py
```

Le premier script initialise la base et les six articles d'origine, le deuxième ajoute 30 articles et le troisième restaure leurs photos locales. Résultat vérifié : **36 articles, 30 photos restaurées, aucune ressource manquante**. Aucun téléchargement Kaggle n'est requis. La base et ses sauvegardes restent dans `server/data/`, exclu de Git.

### Démarrer l'application

Terminal 1 :

```bash
python server/app.py --port 8765 --demo
```

Terminal 2 :

```bash
flutter run -d chrome
```

Le backend écoute sur http://127.0.0.1:8765. Laisser les deux terminaux ouverts.

### Comptes locaux de démonstration

| Identifiant | Mot de passe de démonstration | Rôle |
| --- | --- | --- |
| yassine | Atelier2026! | Client |
| demo | Demo2026! | Vendeur |

Ces identifiants sont publics, fictifs et réservés à la démonstration locale. L'option `--demo` crée les comptes absents sans modifier les rôles des comptes existants. Ne pas utiliser ces mots de passe en production.

## Classification des images

Flutter extrait un échantillon RGB de 48 × 48 pixels depuis une photo JPEG, PNG ou WebP. Python isole la silhouette et calcule des caractéristiques de forme. Le classifieur des cinq plus proches voisins compare ces caractéristiques à des exemples synthétiques étiquetés pour six classes : Haut, Pantalon, Short, Robe, Pull et Veste.

Les photos frontales sur fond uni sont les entrées visées. Ce modèle pédagogique n'est pas un réseau neuronal entraîné sur un grand corpus de photos réelles ; aucune précision généralisable n'est revendiquée.

## Business Intelligence

L'espace vendeur propose des indicateurs commerciaux, des graphiques d'évolution et de répartition, des périodes de 7, 30 et 365 jours et un export CSV. Les commandes annulées sont exclues des statistiques commerciales.

## Sécurité et intégrité

- Hachage des mots de passe PBKDF2-SHA256 et des jetons de session.
- Contrôle des accès par rôle côté serveur et isolation des données clients.
- Requêtes SQL paramétrées et transactions pour les stocks.
- Tests d'achat concurrent et de restitution du stock lors d'une annulation.

## Tests et validation

```bash
flutter analyze
flutter test
python -m unittest discover -s test -p "test_*.py" -v
flutter build web --release
```

Résultats observés le 5 décembre 2026 :

| Vérification | Résultat |
| --- | --- |
| Flutter Analyze | Aucune erreur signalée |
| Tests Flutter | 4/4 |
| Tests Python | 7/7 |
| Compilation Web Release | Réussie |
| Reconstruction sur base vierge | 36 articles |

Ces résultats correspondent aux tests locaux réalisés ; ils ne constituent pas une certification de sécurité.

## Organisation

```text
lib/                         Interface Flutter et client HTTP
server/app.py                API REST et persistance
server/classifier.py         Classification KNN
server/seed_products.py      Catalogue supplémentaire
server/restore_catalogue_images.py
server/catalogue/            Photos des six articles initiaux
photos_atelier/              Photos locales des 30 autres articles
test/                        Tests Flutter et Python
web/                         Configuration web
```

## Limites

Projet académique local : paiement simulé, comptes de démonstration publics, HTTP local. Un déploiement réel nécessiterait notamment HTTPS, une gestion sécurisée des comptes et des secrets, une limitation des tentatives de connexion et des tests complémentaires. La publication GitHub ne constitue pas un hébergement de l'application.

## Auteur

Yassine Benkassou — EMSI  
Ingénierie informatique, Big Data et Intelligence Artificielle — TP2, 2026.
