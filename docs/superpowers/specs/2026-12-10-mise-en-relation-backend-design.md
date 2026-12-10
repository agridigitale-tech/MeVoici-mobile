# Me Voici — mise en relation clients / micro-entreprises + backend

Date : 2026-12-10 · Statut : approuvé

## 1. Intention

Me Voici devient une plateforme de **mise en relation** entre :

- des **clients** qui cherchent des produits locaux, dans les 8 pays de l'UEMOA ;
- des **micro-entreprises** qui produisent ou transforment ces produits.

Pourquoi : beaucoup de ces micro-entreprises n'atteignent pas un large public.
Leur présentation est peu soignée, ou se limite à un catalogue statique sans
échange. Me Voici leur donne une vitrine soignée et des échanges directs avec les
clients : messagerie dans l'app et WhatsApp en un clic.

Contrainte forte : **simplifier la vie des producteurs**. Beaucoup évitent la
technique. Pour eux, une boutique ne doit pas devenir une tâche de plus.

## 2. Objectifs, non-objectifs, anti-objectifs

**Objectifs**

- Supprimer l'onboarding : l'app s'ouvre directement sur l'accueil.
- Deux façons de gérer une boutique :
  - **gérée** : l'équipe Me Voici saisit les produits depuis un back-office web ;
  - **autonome** : le producteur gère lui-même depuis l'app.
  - Une boutique gérée peut devenir autonome sans être recréée.
- Fiche produit complète : photos, description, prix facultatif, boutique, et deux
  actions « Écrire » (messagerie) et « WhatsApp ».
- Messagerie directe client ↔ boutique :
  - temps réel ;
  - notifications push ;
  - la conversation s'ouvre avec la **fiche du produit** concerné.
- Comptes :
  - Google ;
  - ou email + mot de passe ;
  - ou numéro de téléphone + mot de passe.
- Le catalogue, les promotions et les likes viennent du backend. Le classement
  par localisation existe déjà : même ville, puis même pays, puis UEMOA.
- Backend NestJS déployable sur Render. Base MongoDB Atlas.

**Non-objectifs (pas maintenant)**

- Commande, panier, paiement, livraison dans l'app. **La vente se conclut hors de
  l'app.**
- Vraie reconnaissance d'image. La recherche par photo reste un mock côté serveur
  (endpoint prêt).
- Promotions payantes ou « boost » par les producteurs. Les bannières sont gérées
  par l'admin.
- Code par SMS (OTP).

**Anti-objectifs (échec même si ça « marche »)**

- Un producteur doit remplir un long formulaire avant d'exister.
- Un client doit créer un compte pour regarder ou pour ouvrir WhatsApp.
- Des données personnelles fuient : numéro de téléphone, email, messages.

## 3. Contraintes

- **Render** :
  - en offre gratuite, le service s'endort après 15 min d'inactivité ;
  - le réveil prend environ 1 min et coupe les WebSockets ;
  - pas de disque persistant.
  - Pour la production : plan Starter (~7 $/mois).
- **Images** : jamais sur le disque Render. Stockage Cloudinary (offre gratuite),
  envoi **signé** depuis l'app.
- **MongoDB Atlas M0**. Render gratuit n'a pas d'IP fixe, donc l'accès réseau est
  ouvert (0.0.0.0/0). Ce n'est acceptable qu'avec un utilisateur DB au moindre
  privilège et un mot de passe long. À durcir plus tard : IP statiques Render
  (payant) ou Atlas Private Endpoint.
- **SMS** : aucun SMS. Un compte créé uniquement par téléphone se récupère via le
  support (§7.4).
- Le projet Flutter `mevoici` existe déjà (Flutter 3.44, Material 3). Le backend
  va dans `server/` à la racine du même dossier.

## 4. Approches considérées

| | Approche | Pour | Contre |
|---|---|---|---|
| **A ✅ choisie** | Node.js + TypeScript, **NestJS**, Mongoose, Socket.IO, AdminJS | Structure modulaire (guards, DTO validés), écosystème le plus large, back-office auto-généré, déploiement Render standard | Un second langage à côté de Dart |
| B | Python FastAPI + Beanie | Lisible, rapide | Temps réel et back-office plus artisanaux |
| C | Dart (Dart Frog / Serverpod) | Même langage que l'app | Serverpod est fait pour Postgres ; petit écosystème, pas de back-office, risqué |

Choix de l'utilisateur : **A**.

## 5. Décisions prises avec l'utilisateur

1. Pas d'onboarding.
2. Boutique **gérée** ou **autonome**, au choix du producteur.
3. Connexion : Google, ou email/téléphone + mot de passe.
4. Vente hors de l'app. La conversation porte la fiche produit.
5. Backend NestJS + MongoDB Atlas, hébergé sur Render.

## 6. Décisions de conception (proposées par Claude, à corriger si besoin)

- Le **client voit tout sans compte**. Un compte est demandé seulement pour :
  écrire dans l'app, liker, créer une boutique.
- **WhatsApp** : un lien `https://wa.me/<numéro E.164 sans +>?text=<message>` avec
  le nom du produit et un lien vers sa fiche. Aucune intégration serveur.
- **Back-office** : AdminJS sur le même serveur, à `/admin`. Il sert à l'équipe à
  gérer utilisateurs, boutiques, produits, promotions et à modérer.
- **Navigation basse de l'app** :
  - Accueil · Catégories · **Messages** (remplace « Panier », sans objet sans
    vente) · Compte.
  - « Compte » contient : favoris, « Ma boutique » (si producteur), « Devenir
    producteur ».
- **Email de récupération** : Brevo (300 emails/jour gratuits) via SMTP ou API.
- **Notifications push** : Firebase Cloud Messaging (gratuit).
- **Prix** : facultatif. S'il est absent, la fiche affiche « Prix sur demande ».
  Les cartes de la grille restent sans prix.

## 7. Backend (`server/`)

### 7.1 Pile

- NestJS 11, TypeScript strict, Node 22 LTS.
- `@nestjs/mongoose`.
- `@nestjs/config` + validation du `.env` au démarrage avec zod. Le serveur refuse
  de démarrer si une variable manque.
- `class-validator` / `class-transformer` avec
  `ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true })`.
- Authentification :
  - `@nestjs/jwt` ;
  - mots de passe en `argon2` (argon2id) ;
  - Google via `google-auth-library` (vérifie l'ID token côté serveur, `aud` =
    client IDs Android/iOS/web).
- `@nestjs/throttler`, `helmet`, `nestjs-pino` (logs JSON, sans mot de passe,
  token ou numéro).
- Temps réel : `@nestjs/websockets` + `socket.io`.
- Notifications : `firebase-admin`.
- Images : `cloudinary`.
- Tests : Jest + `mongodb-memory-server` (e2e par module).

### 7.2 Modules

`config`, `auth`, `users`, `shops`, `products`, `likes`, `promos`, `uploads`,
`conversations` (REST + gateway), `notifications`, `admin`, `health`.

### 7.3 Modèle de données

```
User
  _id, name, email? (unique sparse, minuscules), phone? (E.164, unique sparse),
  passwordHash?, googleId? (unique sparse), avatarUrl?,
  roles: ['client' | 'producer' | 'admin'] (défaut ['client']),
  country?, city?, status: 'active' | 'suspended', mustChangePassword: bool,
  fcmTokens: [{ token, platform, updatedAt }] (max 5, les plus anciens supprimés),
  createdAt, updatedAt
  Invariant : au moins un de email | phone | googleId.

Shop
  _id, slug (unique), name, description, category,
  country (code UEMOA), city, whatsappPhone (E.164),
  logo?: Image, cover?: Image,
  ownerId?: User._id   (null = boutique gérée par l'équipe)
  managed: boolean, status: 'draft' | 'pending' | 'published' | 'suspended',
  verified: boolean, likesCount, createdAt, updatedAt

Product
  _id, shopId, name, nameFolded (sans accents, minuscules, pour la recherche),
  description, category, images: Image[] (1..6),
  price?: { amount: int (FCFA), unit: 'kg' | 'litre' | 'pièce' | 'pot' | ... },
  country, city (dénormalisés depuis Shop, recopiés si la boutique change),
  likesCount, status: 'draft' | 'published' | 'hidden', createdAt, updatedAt
  Index : { status, country, likesCount: -1 }, { shopId }, texte sur name/description.

Image = { url, publicId, width, height }

Like  { userId, productId, createdAt }  unique(userId, productId)

Promo
  title, subtitle, label, kind: 'presentation' | 'promotion' | 'nouveau' | 'campagne',
  image: Image, bg, fg, countries: string[] (vide = tous),
  target?: { productId? | shopId? }, startsAt, endsAt, active

Conversation
  clientId, shopId, productId (le produit à l'origine),
  lastMessage: { text, at, senderSide }, unread: { client: int, shop: int },
  createdAt, updatedAt
  unique(clientId, shopId) : une conversation par couple, la fiche produit
  arrive comme message.

Message
  conversationId, senderId, senderSide: 'client' | 'shop',
  type: 'text' | 'product',
  text? (1..2000 caractères),
  product?: { id, name, image, price? } (instantané au moment de l'envoi),
  createdAt
  Index : { conversationId, createdAt: -1 }

RefreshToken
  userId, tokenHash (sha256), family (uuid), expiresAt, revokedAt?, replacedBy?
  TTL sur expiresAt.

PasswordReset
  userId, tokenHash, expiresAt (30 min), usedAt?
  TTL.
```

### 7.4 Authentification et sécurité

- **Inscription** : `name` + (`email` ou `phone`) + `password`.
  - Mot de passe : 8 caractères minimum, comparé à une liste de mots de passe
    courants.
  - Le téléphone est normalisé en E.164 avec `libphonenumber-js`. Seuls les
    indicatifs UEMOA sont acceptés.
- **Connexion** : identifiant (email ou téléphone) + mot de passe. Toujours le même
  message d'erreur et le même temps de réponse, pour ne pas révéler si le compte
  existe.
- **Google** : l'app envoie l'`idToken`, le serveur le vérifie.
  - Pas de liaison automatique en v1 : les emails des comptes « mot de passe »
    ne sont pas vérifiés. Lier automatiquement permettrait de voler un compte.
  - Si l'email Google existe déjà sur un compte « mot de passe » : refus avec
    « Un compte existe avec cet email, connectez-vous avec votre mot de passe ».
  - Sinon : nouveau compte. *(Choix de Claude.)*
- **Jetons** :
  - access JWT de 15 min (`sub`, `roles`) ;
  - refresh opaque de 30 jours, stocké haché, **rotation à chaque usage** ;
  - un refresh réutilisé révoque toute sa famille.
  - Côté app : `flutter_secure_storage`.
- **Mot de passe oublié** :
  - compte avec email : lien à usage unique, valable 30 min, envoyé via Brevo.
    La réponse est toujours `204`.
  - compte téléphone seul : l'écran propose « Contacter le support sur WhatsApp ».
    Un admin vérifie l'identité, puis génère un mot de passe temporaire depuis
    AdminJS. Le changement est forcé à la connexion suivante
    (`mustChangePassword`).
- **Limites de débit (throttler)** :
  - global : 100 req/min/IP ;
  - `/auth/*` : 5 req/min par IP + identifiant ;
  - envoi de messages : 30/min/utilisateur.
- **Autorisations (guards)** :
  - `JwtAuthGuard` ;
  - `RolesGuard` ;
  - `ShopOwnerGuard` : propriétaire de la boutique, ou admin pour une boutique
    gérée ;
  - `ConversationMemberGuard`.
- **Ce qui est exposé** :
  - le numéro WhatsApp de la boutique est public, c'est voulu ;
  - le téléphone et l'email d'un **utilisateur** ne sont jamais exposés.
    Les sérialiseurs listent les champs autorisés.
- **Images** :
  - le serveur signe un envoi Cloudinary : dossier imposé, `allowed_formats`
    jpg/png/webp, 8 Mo max, transformation de redimensionnement ;
  - il n'accepte ensuite que des `publicId` de son propre dossier.
- **HTTP** :
  - `helmet` ;
  - CORS limité à l'origine du back-office (l'app mobile n'a pas besoin de CORS) ;
  - taille de corps de requête : 100 ko.
- **Secrets** : uniquement dans les variables d'environnement Render.
  `server/.env.example` est versionné, `.env` ne l'est jamais.

### 7.5 API REST (`/v1`)

Réponses en JSON. Pagination par curseur : `?cursor=&limit=` (20 par défaut,
50 maximum).

```
Auth
  POST /auth/register          POST /auth/login           POST /auth/google
  POST /auth/refresh           POST /auth/logout
  POST /auth/forgot-password   POST /auth/reset-password
Moi
  GET/PATCH /me                POST /me/password
  PUT /me/fcm-token            DELETE /me/fcm-token
  GET /me/likes
Catalogue (public)
  GET /products?q=&category=&country=&city=&shopId=&cursor=
      (classement : même ville > même pays > UEMOA, puis likesCount)
  GET /products/suggest?q=&country=&city=     (≤ 6, préfixe puis début de mot, sans accents)
  GET /products/:id
  GET /shops/:slug             GET /shops/:id/products
  GET /promos?country=
  POST /search/image           (multipart ≤ 5 Mo ; mock : { matches: [], similar: [...] })
Likes
  PUT /products/:id/like       DELETE /products/:id/like   (idempotents, compteur en $inc)
Producteur
  POST /shops                  (devenir producteur, formulaire court : nom, catégorie, ville, WhatsApp)
  GET /me/shop                 PATCH /shops/:id
  POST /shops/:id/products     PATCH /products/:id     DELETE /products/:id
  POST /uploads/signature      → { signature, timestamp, folder, apiKey, cloudName }
Messagerie
  GET  /conversations?cursor=               (vue client et vue boutique)
  POST /conversations { shopId, productId } (idempotent : retrouve ou crée, puis ajoute un message 'product')
  GET  /conversations/:id/messages?before=
  POST /conversations/:id/messages { text }
  POST /conversations/:id/read
Santé
  GET /health                  (ping DB, utilisé par Render)
```

### 7.6 Temps réel

- Socket.IO sur le même service, namespace `/chat`.
- Authentification au handshake par l'access JWT. Il est revérifié à la reconnexion.
- Chaque socket rejoint la room `user:<id>`. Le propriétaire d'une boutique rejoint
  aussi `shop:<id>`.
- **Le REST fait foi** :
  - un message est toujours créé par `POST /messages` ;
  - le serveur émet ensuite `message:new` et `conversation:updated` vers les rooms ;
  - si le destinataire n'a aucun socket connecté, il reçoit une notification FCM.
- Le WebSocket ne sert qu'à pousser les événements. Si Render s'endort ou si le
  réseau coupe, rien ne se perd : l'app recharge au retour.
- Un seul instance Render, donc pas d'adaptateur Redis. Si on passe à plusieurs
  instances : `@socket.io/redis-adapter`.

### 7.7 Back-office (`/admin`)

- AdminJS + `@adminjs/mongoose`, monté dans Nest.
- Session par cookie sécurisé, séparée de l'API. Réservé au rôle `admin`.
- Ressources :
  - Users : suspendre, réinitialiser le mot de passe ;
  - Shops : créer une boutique gérée, passer en autonome en assignant `ownerId`,
    publier, suspendre, vérifier ;
  - Products ;
  - Promos.
- Envoi d'images Cloudinary depuis le back-office.
- Risque connu : AdminJS v7 est ESM-only, alors que Nest compile en CommonJS.
  - Solution prévue : import dynamique via `@adminjs/nestjs`, ou build Nest en
    ESM.
  - Si l'intégration bloque plus d'une demi-journée : back-office minimal en
    pages servies par Nest (formulaires CRUD sur les mêmes services). À signaler
    à l'utilisateur.

### 7.8 Déploiement

- `render.yaml` (Blueprint) :
  - web service Node, `rootDir: server` ;
  - `buildCommand: npm ci && npm run build`, `startCommand: node dist/main.js` ;
  - `healthCheckPath: /v1/health`.
- Variables d'environnement :
  - `MONGODB_URI`, `JWT_SECRET` (≥ 32 octets) ;
  - `GOOGLE_CLIENT_IDS`, `CLOUDINARY_*`, `FIREBASE_SERVICE_ACCOUNT` (JSON base64) ;
  - `BREVO_*`, `ADMIN_SESSION_SECRET`, `ADMIN_ORIGIN`, `APP_PUBLIC_URL`.
- Script `npm run seed` : importe le catalogue mock actuel (8 produits, 5 promos)
  dans des boutiques gérées, et crée un admin depuis `ADMIN_EMAIL` /
  `ADMIN_PASSWORD`.
- `npm run create-admin` pour la production.

## 8. App Flutter

**Suppressions**

- `onboarding_screen.dart`, l'asset `onboarding_bg.jpg`, la clé
  `onboarding_done`, le paramètre `showOnboarding`.
- La route initiale devient `/home`.

**Ajouts**

- Paquets : `dio`, `flutter_secure_storage`, `google_sign_in`, `socket_io_client`,
  `firebase_core`, `firebase_messaging`, `url_launcher`, `cached_network_image`.
- `lib/api/` :
  - client `dio` : base URL par `--dart-define=API_URL` ;
  - intercepteur qui ajoute l'access token et rafraîchit **une seule fois** sur
    401, en sérialisant les refresh concurrents.
- `lib/catalog.dart` : les fonctions mock sont remplacées par des appels API. Les
  modèles `Product` et `Promo` gardent leurs champs actuels, plus `id`, `shopId`,
  `images`, `price`.
- Écrans :
  - **Fiche produit** : galerie, nom, likes, prix ou « Prix sur demande »,
    description, carte boutique. Barre basse avec « Écrire » et « WhatsApp ».
  - **Boutique** : couverture, logo, description, ville, badge « Vérifiée »,
    grille de ses produits, WhatsApp.
  - **Connexion / inscription** : un seul écran à onglets, avec « Continuer avec
    Google ». Il s'ouvre au moment où un compte devient nécessaire, puis l'action
    reprend.
  - **Messages** : liste des conversations (badges non lus) et écran de
    conversation (bulle « fiche produit » cliquable, envoi optimiste,
    chargement des anciens messages).
  - **Compte** : profil, favoris, ville, « Ma boutique » / « Devenir producteur »,
    déconnexion.
  - **Espace producteur** :
    - « Devenir producteur » : 4 champs ;
    - « Ma boutique » : modifier, liste des produits ;
    - « Ajouter un produit » en 3 étapes : photo (caméra/galerie, réutilise le
      code du scan), nom, prix facultatif. Publication immédiate si la
      boutique est validée (§10).
- Gestion d'état : `ChangeNotifier` + `ListenableBuilder`, comme `userLocation`
  aujourd'hui. Pas de nouvelle librairie d'état.
- Hors-ligne : en cas d'erreur réseau, un message avec « Réessayer ». Pas de cache
  local du catalogue en v1.

## 9. Découpage en lots

1. **Socle backend** : projet Nest, config validée, Mongo, health, auth complète,
   users, tests e2e, `render.yaml`.
2. **Catalogue** : shops, products (classement, suggestions), promos, likes,
   uploads signés, seed.
3. **Messagerie** : conversations REST, gateway Socket.IO, FCM.
4. **Back-office** AdminJS.
5. **App** :
   - suppression de l'onboarding, client API, catalogue réel ;
   - fiche produit + WhatsApp ;
   - auth ;
   - messagerie ;
   - espace producteur ;
   - mise à jour des tests et goldens.

Chaque lot se termine avec ses tests au vert (`npm test`, `flutter analyze`,
`flutter test`).

## 10. Décisions sur les questions ouvertes (utilisateur, 2026-12-10)

1. **Boutique gérée : pas de messagerie dans l'app.**
   - Seul le bouton WhatsApp est proposé.
   - « Écrire » apparaît seulement si `ownerId` est défini.
   - `POST /conversations` sur une boutique sans propriétaire répond
     `409 shop_not_reachable_in_app`.
2. **Boutique autonome : validation de la boutique une seule fois.**
   - `POST /shops` crée la boutique en `pending`.
   - Un admin passe la boutique en `published` depuis le back-office.
   - Ensuite, les produits du producteur sont publiés immédiatement.
   - Un produit d'une boutique non `published` n'apparaît jamais dans le
     catalogue public.
   - L'admin peut masquer un produit (`hidden`) ou suspendre la boutique.

## 11. Laissé au constructeur

- Noms de fichiers, découpage interne des modules, schémas DTO exacts.
- Seuils du throttler, s'ils restent dans l'esprit du §7.4.
- Rendu visuel des nouveaux écrans, dans le style existant : vert `#4C9601`,
  Plus Jakarta Sans, sans ombre au repos, sans dégradé.
