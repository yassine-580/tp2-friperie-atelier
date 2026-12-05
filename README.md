# Friperie Atelier

Projet Flutter Web autonome du TP2 MIAGE–EMSI.

## Lancer sur Chrome

Depuis la racine du projet, ouvrez deux terminaux et laissez le serveur tourner.

Terminal 1

    python server/app.py

Terminal 2

    flutter pub get
    flutter run -d chrome

Prérequis. Flutter 3.50 et Python 3.11 avec SQLite 3.35 ou supérieur. Le serveur Python utilise uniquement la bibliothèque standard. La base est créée au démarrage dans server/data/boutique.sqlite3.

## Comptes de démonstration

| Login | Password |
| --- | --- |
| yassine (client) | Atelier2026! |
| demo (vendeur) | Demo2026! |

Le client peut parcourir le catalogue, gérer ses favoris et son profil, ajouter des articles au panier et choisir un mode de paiement. Le vendeur peut consulter le catalogue et publier des vêtements, mais ne peut pas acheter. Les droits sont contrôlés par l’API, pas uniquement masqués dans l’interface. Les comptes et le catalogue sont initialisés au premier démarrage ; les modifications subsistent lors du redémarrage.

## Fonctionnalités

- US1. Connexion vérifiée en base et validation des champs.
- US2. Catalogue et navigation Acheter, Favoris, Panier et Profil.
- US3. Fiche avec image, titre, catégorie, taille, marque, prix et ajout au panier.
- US4. Panier par compte, suppression et total dynamique.
- US5. Profil modifiable, mot de passe masqué et déconnexion.
- US6. Publication avec photo et catégorie calculée automatiquement.
- Favoris. Le cœur sur la carte ou la fiche d’un vêtement permet de l’enregistrer ou de le retirer. L’onglet Favoris affiche la sélection du compte connecté.

## Classification des images

Le formulaire accepte une photo JPEG, PNG ou WebP. Flutter extrait un échantillon RGB de 48 × 48 pixels. Python isole la silhouette, mesure ses proportions et l’occupation de la silhouette dans une grille, puis compare ces mesures à des exemples synthétiques étiquetés. Le classifieur des cinq plus proches voisins couvre Haut, Pantalon, Short, Robe, Pull et Veste. La catégorie obtenue est en lecture seule. Les photos frontales d’un vêtement sur fond uni sont les entrées visées. Les ombres marquées, les fonds chargés et les coupes proches peuvent perturber la prédiction.

Les six photos de démonstration du catalogue ont été générées pour le TP. Elles sont dans server/catalogue et peuvent être réutilisées pour essayer le formulaire.

## Organisation

- lib/ contient l’interface, la navigation et le client HTTP.
- server/app.py contient l’API locale et la persistance SQLite.
- server/classifier.py contient le prétraitement et le classifieur.
