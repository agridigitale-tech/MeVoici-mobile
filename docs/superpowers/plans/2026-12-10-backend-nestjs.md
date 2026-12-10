# Backend Me Voici (NestJS) — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** API REST + temps réel + back-office pour la mise en relation
clients / micro-entreprises, déployable sur Render avec MongoDB Atlas.

**Architecture :**

- Un seul service NestJS dans `server/`, avec un module par domaine.
- Le REST fait foi. Socket.IO ne fait que pousser les événements, et FCM prend le
  relais quand le destinataire est hors ligne.
- AdminJS est monté sur `/admin`, dans le même processus.

**Tech Stack :**

- Node 22, NestJS 11, TypeScript strict, Mongoose.
- Auth et sécurité : argon2, @nestjs/jwt, google-auth-library,
  @nestjs/throttler, helmet, nestjs-pino.
- Temps réel et notifications : socket.io, firebase-admin.
- Services externes : cloudinary, Brevo (API HTTP).
- Back-office : AdminJS.
- Tests : Jest + supertest + mongodb-memory-server.

**Spec :** `docs/superpowers/specs/2026-12-10-mise-en-relation-backend-design.md`
(à lire en entier avant de commencer).

## Global Constraints

- Tout le code va sous `server/`. Préfixe global `/v1` (sauf `/admin`).
- Validation globale :
  `ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true })`.
  Corps de requête limité à 100 ko.
- Le `.env` est validé par zod au démarrage. Une variable absente fait quitter
  le processus.
- Le `.env` n'est jamais versionné. `server/.env.example` est versionné.
- Mots de passe :
  - hachage argon2id ;
  - 8 caractères minimum ;
  - refus des mots de passe courants (liste de 1000 dans
    `server/src/auth/common-passwords.txt`).
- Jetons :
  - access JWT de 15 min, payload `{ sub, roles }` ;
  - refresh opaque de 30 jours, haché en sha256 en base ;
  - rotation à chaque usage ; un refresh réutilisé révoque toute sa famille.
- Téléphones :
  - E.164 via libphonenumber-js ;
  - indicatifs autorisés : BJ +229, BF +226, CI +225, GW +245, ML +223,
    NE +227, SN +221, TG +228.
- Emails : stockés en minuscules, sans espaces autour.
- Limites de débit :
  - global : 100 req/min/IP ;
  - `/auth/*` : 5 req/min ;
  - envoi de messages : 30/min/utilisateur.
- Les réponses publiques n'exposent jamais `email`, `phone`, `passwordHash`,
  `googleId` ou `fcmTokens` d'un utilisateur. Le `whatsappPhone` d'une boutique
  est public.
- Pagination :
  - par curseur, `limit` 20 par défaut, 50 au maximum ;
  - format de réponse `{ items, nextCursor }`, où `nextCursor` vaut null s'il n'y
    a plus de page.
- Messages d'erreur : en français pour l'utilisateur, avec un `code` stable
  (`invalid_credentials`, `shop_not_reachable_in_app`…).
- Pays acceptés : `BJ BF CI GW ML NE SN TG`.
- Boutiques :
  - une boutique sans `ownerId` (gérée) ne peut pas recevoir de conversation :
    `409 shop_not_reachable_in_app` ;
  - un produit n'est public que si `product.status = published` **et**
    `shop.status = published`.
- Le dossier n'est pas un dépôt git, donc aucune étape « commit » dans ce plan.
  Si l'utilisateur lance `git init`, commiter à la fin de chaque tâche.

## Review Focus

1. **Même numéro écrit autrement** : `90 12 34 56` avec `country: TG`,
   `+228 90123456` et `0022890123456` désignent le même compte. Une deuxième
   inscription répond `409 identifier_taken`. Test dans la tâche 2.
2. **Majuscules dans l'email** : `Ama@Mail.com` à l'inscription puis
   `ama@mail.com` à la connexion doivent réussir. Test dans la tâche 2.
3. **Caractères spéciaux dans la recherche** : `miel (bio)`, `.*` ou `[`
   renvoient 200 sans erreur ni regex injectée. Test dans la tâche 6.
4. **Modifier ce qui ne nous appartient pas** : un producteur qui modifie la
   boutique ou le produit d'un autre reçoit 403. Les produits d'une boutique
   `pending` restent invisibles dans `/products`. Tests dans les tâches 5 et 6.
5. **Écrire à sa propre boutique** : le propriétaire qui ouvre une conversation
   avec sa boutique reçoit `400 cannot_message_own_shop`. Liker deux fois ne
   compte qu'une fois. Tests dans les tâches 7 et 10.

---

### Task 1: Socle — projet, config, Mongo, santé, Render

**Files:**
- Create: `server/` (Nest CLI), `server/src/config/env.ts`, `server/src/health/health.controller.ts`, `server/src/main.ts`, `server/src/app.module.ts`, `server/.env.example`, `server/test/utils/app.ts`, `render.yaml` (racine), `server/.gitignore`
- Test: `server/test/health.e2e-spec.ts`, `server/src/config/env.spec.ts`

**Interfaces:**
- Produces :
  - `Env` (type zod inféré) et `loadEnv(raw: NodeJS.ProcessEnv): Env`, qui lève une erreur listant les clés invalides ;
  - le token d'injection `ENV` ;
  - `createTestApp(): Promise<{ app: INestApplication; mongo: MongoMemoryServer; close(): Promise<void> }>` dans `test/utils/app.ts`, qui applique exactement la configuration de `main.ts` via la fonction partagée `configureApp(app)` exportée par `src/main.ts`.

- [ ] **Step 1 :** `npx @nestjs/cli new server --package-manager npm --strict --skip-git`. Ajouter les dépendances : `@nestjs/mongoose mongoose @nestjs/config zod class-validator class-transformer helmet nestjs-pino pino-http @nestjs/throttler` et en dev `mongodb-memory-server supertest @types/supertest`.
- [ ] **Step 2 : tests qui échouent.**
  - `env.spec.ts` : `loadEnv({})` lève une erreur dont le message contient `MONGODB_URI` et `JWT_SECRET`.
  - `loadEnv` avec un `JWT_SECRET` de 10 caractères lève une erreur (minimum 32).
  - `health.e2e-spec.ts` : `GET /v1/health` → 200 `{ status: 'ok', db: 'up' }`.
  - En-tête `x-powered-by` absent (helmet).
  - Un corps JSON de 200 ko → 413.
- [ ] **Step 3 :** lancer `cd server && npm test && npm run test:e2e`. Résultat attendu : FAIL.
- [ ] **Step 4 : implémenter.**
  - Variables de `Env` :
    - `NODE_ENV`, `PORT` (défaut 3000), `MONGODB_URI`, `JWT_SECRET` (min 32) ;
    - `GOOGLE_CLIENT_IDS` (liste séparée par des virgules) ;
    - `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET`, `CLOUDINARY_FOLDER` (défaut `mevoici`) ;
    - `FIREBASE_SERVICE_ACCOUNT` (base64, optionnel en test) ;
    - `BREVO_API_KEY`, `MAIL_FROM` (optionnels en test) ;
    - `APP_PUBLIC_URL`, `ADMIN_ORIGIN`, `ADMIN_SESSION_SECRET` (min 32).
  - Dans `NODE_ENV=test`, les variables des services externes sont optionnelles.
  - `configureApp` :
    - `setGlobalPrefix('v1', { exclude: ['admin(.*)'] })` ;
    - helmet, ValidationPipe, `json({ limit: '100kb' })` ;
    - CORS `{ origin: env.ADMIN_ORIGIN, credentials: true }` ;
    - logger pino avec `redact: ['req.headers.authorization', '*.password', '*.phone', '*.email']`.
  - `/health` fait un `db.admin().ping()`. Si la base ne répond pas : 503 `{ status: 'error', db: 'down' }`.
- [ ] **Step 5 :** `render.yaml` :
  - `services: - type: web, runtime: node, name: mevoici-api, rootDir: server` ;
  - `buildCommand: npm ci && npm run build`, `startCommand: node dist/main.js` ;
  - `healthCheckPath: /v1/health`, `plan: starter` ;
  - `envVars` avec `sync: false` pour chaque secret.

  `.env.example` contient toutes les clés, sans valeurs réelles.
- [ ] **Step 6 :** relancer les tests. Résultat attendu : PASS. Puis `npm run build` doit passer sans erreur.

### Task 2: Utilisateurs + inscription / connexion / refresh / logout

**Files:**
- Create: `server/src/users/user.schema.ts`, `users.service.ts`, `users.module.ts`, `server/src/auth/{auth.module,auth.controller,auth.service,tokens.service,refresh-token.schema,jwt.guard,roles.guard,roles.decorator,current-user.decorator,dto/*}.ts`, `server/src/common/phone.ts`, `server/src/auth/common-passwords.txt`
- Test: `server/src/common/phone.spec.ts`, `server/test/auth.e2e-spec.ts`

**Interfaces:**
- Consumes : `createTestApp`.
- Produces :
  - `normalizePhone(input: string, country?: CountryCode): string | null`, qui renvoie un E.164 ou null si le numéro est invalide ou hors UEMOA ;
  - `UsersService.findByIdentifier(id: string): Promise<UserDoc | null>`, où l'identifiant est un email ou un téléphone ;
  - `UsersService.toPublic(u): { id, name, avatarUrl, roles, country, city }` et `toSelf(u)` (`toPublic` plus `email`, `phone`, `mustChangePassword`) ;
  - `TokensService.issue(user): Promise<{ accessToken: string; refreshToken: string; expiresIn: 900 }>` et `rotate(refreshToken): Promise<same>` ;
  - les guards `JwtAuthGuard`, `RolesGuard`, le décorateur `@Roles('admin' | 'producer')` et `@CurrentUser() → { id: string; roles: Role[] }`.

- [ ] **Step 1 : tests qui échouent.**
  - `phone.spec.ts` :
    - `normalizePhone('90 12 34 56','TG')`, `normalizePhone('+228 90123456')` et `normalizePhone('0022890123456')` renvoient tous `'+22890123456'` ;
    - `normalizePhone('+33612345678')` renvoie `null`.
  - `auth.e2e-spec.ts` :
    - `POST /v1/auth/register {name:'Ama', email:'Ama@Mail.com', password:'karite-2026'}` → 201 avec `{ user:{ email:'ama@mail.com' }, accessToken, refreshToken }`.
    - Le même email répond `409 { code:'identifier_taken' }`.
    - L'inscription par téléphone `{name, phone:'90 12 34 56', country:'TG', password}` → 201. Puis `phone:'+228 90123456'` → 409.
    - `password:'password'` → `400 { code:'weak_password' }`.
    - Sans email ni téléphone → 400.
    - `POST /v1/auth/login {identifier:'ama@mail.com', password}` → 200. Avec `identifier:'+22890123456'` → 200.
    - Mauvais mot de passe et compte inconnu donnent la même réponse : `401 { code:'invalid_credentials' }`.
    - `POST /v1/auth/refresh {refreshToken}` → 200 avec un nouveau couple. L'ancien refresh réutilisé → 401, et le nouveau est **lui aussi** refusé ensuite (famille révoquée).
    - `POST /v1/auth/logout {refreshToken}` → 204. Ce refresh → 401 ensuite.
    - La 6e tentative de login en 1 min → 429.
    - Un utilisateur `status:'suspended'` qui se connecte → `403 { code:'account_suspended' }`.
- [ ] **Step 2 :** lancer `npm run test:e2e -- auth` et `npm test -- phone`. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.**
  - Schémas User et RefreshToken selon spec §7.3. Index uniques sparse : `email`, `phone`, `googleId`. Index TTL sur `expiresAt`.
  - Le refresh est `randomBytes(48).toString('base64url')`. La base ne stocke que son `sha256`.
  - En cas de compte inconnu, le login exécute quand même un `argon2.verify` sur un hash factice, pour un temps de réponse constant.
  - Throttler nommé `auth`, appliqué au contrôleur auth.
- [ ] **Step 4 :** relancer les mêmes tests. Résultat attendu : PASS.

### Task 3: Google, mot de passe oublié / réinitialisation, mail

**Files:**
- Create: `server/src/auth/google.service.ts`, `server/src/auth/password-reset.schema.ts`, `server/src/mail/mail.service.ts`, `server/src/mail/mail.module.ts`
- Modify: `auth.controller.ts`, `auth.service.ts`
- Test: `server/test/auth-google-reset.e2e-spec.ts`

**Interfaces:**
- Produces :
  - `GoogleService.verify(idToken: string): Promise<{ sub: string; email?: string; name: string; picture?: string }>` ;
  - `MailService.send(to: string, subject: string, html: string): Promise<void>`. En test, le service est remplacé par un faux qui enregistre les envois.

- [ ] **Step 1 : tests qui échouent** (avec `GoogleService` et `MailService` remplacés via `overrideProvider`).
  - `POST /v1/auth/google {idToken:'ok'}` → 201 et un compte `googleId` créé. Un deuxième appel connecte au même compte, sans doublon.
  - Si l'email Google existe sur un compte mot de passe → `409 { code:'email_has_password_account' }`.
  - `verify` qui lève une erreur → 401.
  - `POST /v1/auth/forgot-password {identifier:'ama@mail.com'}` → 204 et 1 mail envoyé, contenant `${APP_PUBLIC_URL}/reset?token=`.
  - Un identifiant inconnu → 204 et 0 mail.
  - Un compte téléphone seul → 204 et 0 mail.
  - `POST /v1/auth/reset-password {token, password:'nouveau-miel-9'}` → 204. Toutes les familles de refresh de l'utilisateur sont révoquées. Le login avec le nouveau mot de passe → 200.
  - Le même token une deuxième fois → `400 { code:'invalid_token' }`.
- [ ] **Step 2 :** lancer les tests. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.**
  - `GoogleService` utilise `OAuth2Client.verifyIdToken({ idToken, audience: env.GOOGLE_CLIENT_IDS })` et exige `email_verified` quand l'email est présent.
  - Le token de reset fait 32 octets en base64url. La base stocke son sha256 avec `expiresAt = now + 30 min`.
  - `MailService` appelle `POST https://api.brevo.com/v3/smtp/email` via `fetch`, avec un timeout de 10 s. Une erreur est journalisée sans le destinataire et n'est jamais renvoyée au client.
- [ ] **Step 4 :** relancer les tests. Résultat attendu : PASS.

### Task 4: `/me` — profil, mot de passe, jetons FCM, likes

**Files:**
- Create: `server/src/users/me.controller.ts`, `server/src/users/dto/*`
- Test: `server/test/me.e2e-spec.ts`

**Interfaces:**
- Produces :
  - `UsersService.addFcmToken(userId, token, platform: 'android'|'ios'|'web')`, qui garde au plus 5 jetons et retire les plus anciens ;
  - `removeFcmToken(userId, token)`.
  - `GET /me/likes` est branché dans la tâche 7.

- [ ] **Step 1 : tests qui échouent.**
  - `GET /v1/me` sans jeton → 401. Avec jeton → `toSelf`, sans `passwordHash` ni `fcmTokens`.
  - `PATCH /v1/me {name:'Ama K.', city:'Kara', country:'TG'}` → 200.
  - `PATCH {roles:['admin']}` → 400 (champ non autorisé).
  - `POST /v1/me/password {current, next}` :
    - avec le bon `current` → 204, et `mustChangePassword` passe à false ;
    - avec un mauvais → 401.
  - `PUT /v1/me/fcm-token` × 6 jetons différents → la base n'en garde que les 5 derniers.
  - `DELETE` d'un jeton → retiré.
- [ ] **Step 2 :** lancer les tests. Résultat attendu : FAIL.
- [ ] **Step 3 :** implémenter.
- [ ] **Step 4 :** relancer les tests. Résultat attendu : PASS.

### Task 5: Boutiques

**Files:**
- Create: `server/src/shops/{shop.schema,shops.service,shops.controller,shops.module,shop-owner.guard,dto/*}.ts`, `server/src/common/image.schema.ts`, `server/src/common/countries.ts`
- Test: `server/test/shops.e2e-spec.ts`

**Interfaces:**
- Produces :
  - `ShopsService.create(ownerId, dto): Promise<ShopDoc>`, qui met `status: 'pending'`, `managed: false` et ajoute le rôle `producer` au propriétaire ;
  - `ShopsService.findPublishedBySlug(slug)` ;
  - `ShopsService.findOwned(userId)` ;
  - `ShopsService.assertCanEdit(user, shopId)`, qui lève 403 sauf pour le propriétaire ou un admin ;
  - `ShopsService.toPublic(shop)` : `{ id, slug, name, description, category, country, city, whatsappPhone, logo, cover, verified, managed, reachableInApp: !!ownerId }` ;
  - `ImageSchema` `{ url, publicId, width, height }` et `UEMOA: readonly CountryCode[]`.

- [ ] **Step 1 : tests qui échouent.**
  - `POST /v1/shops {name:'Miel de Kpalimé', category:'agro', country:'TG', city:'Kpalimé', whatsappPhone:'90123456'}` → 201 avec `status:'pending'`, `whatsappPhone:'+22890123456'` et un slug `miel-de-kpalime`.
  - Un deuxième `POST /shops` par le même utilisateur → `409 { code:'already_has_shop' }`.
  - `country:'FR'` → 400.
  - `GET /v1/shops/miel-de-kpalime` → 404 tant que la boutique est `pending`. Après passage à `published` directement en base → 200.
  - `GET /v1/me/shop` → la boutique, y compris si elle est `pending`.
  - `PATCH /v1/shops/:id` par un autre producteur → 403. Par le propriétaire → 200.
  - Un `PATCH` contenant `status`, `verified` ou `ownerId` → 400.
  - Un deuxième nom identique produit le slug `miel-de-kpalime-2`.
- [ ] **Step 2 :** lancer les tests. Résultat attendu : FAIL.
- [ ] **Step 3 :** implémenter. Le slug enlève les accents, met en minuscules et remplace les non-alphanumériques par `-`. En cas de collision, ajouter le suffixe `-N`.
- [ ] **Step 4 :** relancer les tests. Résultat attendu : PASS.

### Task 6: Produits — CRUD producteur, catalogue public classé, suggestions

**Files:**
- Create: `server/src/products/{product.schema,products.service,products.controller,products.module,dto/*}.ts`, `server/src/common/fold.ts`, `server/src/common/cursor.ts`
- Test: `server/src/common/fold.spec.ts`, `server/test/products.e2e-spec.ts`

**Interfaces:**
- Consumes : `ShopsService.assertCanEdit`, `ImageSchema`.
- Produces :
  - `fold(s: string): string`, qui retire les accents et met en minuscules ;
  - `escapeRegex(s: string): string` ;
  - `ProductsService.findPublicById(id)` ;
  - `ProductsService.toCard(p)` : `{ id, name, image, likesCount, country, city, shopId }` ;
  - `ProductsService.toDetail(p, shop)` : la carte plus `images, description, price, category, shop: ShopsService.toPublic` ;
  - `ProductsService.incLikes(id, delta: 1 | -1)`.

- [ ] **Step 1 : tests qui échouent.**
  - `fold('Bissap Séché')` → `'bissap seche'`.
  - Le propriétaire d'une boutique **published** fait `POST /v1/shops/:id/products {name:'Miel naturel', category:'agro', images:[img]}` → 201 et le produit apparaît dans `GET /v1/products`.
  - Avec une boutique `pending` : création 201, mais le produit est absent de `/products`.
  - `images: []` → 400. 7 images → 400.
  - `price: {amount: -5, unit:'kg'}` → 400. Le prix est facultatif.
  - `PATCH` ou `DELETE /v1/products/:id` par un autre utilisateur → 403.
  - Classement : avec des produits en TG/Kara (10 likes), TG/Lomé (50), SN/Dakar (900), `GET /products?country=TG&city=Kara` renvoie, dans l'ordre, Kara puis Lomé puis Dakar.
  - Sans `country` : tri par `likesCount` décroissant.
  - `GET /products?q=miel (bio)` → 200 et `GET /products?q=.*` → 200, sans erreur.
  - `GET /products?q=seche` trouve « Bissap séché ».
  - `GET /v1/products/suggest?q=mie` → 6 éléments au maximum, avec les correspondances en début de nom avant celles en début de mot.
  - Pagination : 25 produits, `limit=20` → 20 éléments et un `nextCursor`. La page suivante → 5 éléments et `nextCursor: null`, sans doublon.
  - `GET /v1/products/:id` d'un produit `hidden` → 404.
- [ ] **Step 2 :** lancer les tests. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.**
  - `nameFolded` est calculé dans un hook `pre('validate')`.
  - `country` et `city` sont recopiés depuis la boutique à la création et lors d'un `PATCH` de la boutique (`ShopsService` appelle `ProductsService.syncLocation(shopId)`).
  - Le catalogue est un pipeline d'agrégation :
    - `$match` : `status: 'published'` et `shopId` parmi les boutiques publiées (`$lookup` ou liste d'ids en cache 60 s) ;
    - filtre `q` sur `nameFolded` avec `escapeRegex(fold(q))` ;
    - `$addFields: { rank: ville = 2, pays = 1, sinon 0 }` ;
    - `$sort: { rank: -1, likesCount: -1, _id: -1 }`.
  - Le curseur est le base64url de `{rank, likesCount, _id}`, pour une pagination par clé stable.
- [ ] **Step 4 :** relancer les tests. Résultat attendu : PASS.

### Task 7: Likes

**Files:**
- Create: `server/src/likes/{like.schema,likes.service,likes.controller,likes.module}.ts`
- Modify: `server/src/users/me.controller.ts` (`GET /me/likes`)
- Test: `server/test/likes.e2e-spec.ts`

**Interfaces:**
- Produces : `LikesService.likedIds(userId, productIds: string[]): Promise<Set<string>>`. `GET /products` et `/products/:id` ajoutent `liked: boolean` quand un jeton est présent. Le guard JWT est optionnel sur ces routes.

- [ ] **Step 1 : tests qui échouent.**
  - `PUT /v1/products/:id/like` deux fois → `likesCount` augmente de 1 seulement.
  - `DELETE` deux fois → diminue de 1 seulement, jamais sous 0.
  - Sans jeton → 401.
  - `GET /v1/me/likes` renvoie les cartes des produits likés, du plus récent au plus ancien.
  - `GET /v1/products` avec jeton → `liked: true` sur le produit liké.
- [ ] **Step 2 :** lancer les tests. Résultat attendu : FAIL.
- [ ] **Step 3 :** implémenter. Le `insertOne` est protégé par l'index unique : une erreur de clé dupliquée `E11000` ne fait rien. On applique `incLikes(+1)` seulement si l'insertion a réussi, et `incLikes(-1)` seulement si `deletedCount === 1`.
- [ ] **Step 4 :** relancer les tests. Résultat attendu : PASS.

### Task 8: Promotions + recherche par image (mock)

**Files:**
- Create: `server/src/promos/{promo.schema,promos.service,promos.controller,promos.module}.ts`, `server/src/search/search.controller.ts`
- Test: `server/test/promos-search.e2e-spec.ts`

- [ ] **Step 1 : tests qui échouent.**
  - `GET /v1/promos?country=TG` renvoie les promos `active`, dans leur période de validité, dont `countries` est vide ou contient `TG`.
  - Une promo expirée est exclue. Une promo `countries:['BF']` est exclue pour `TG`.
  - `POST /v1/search/image` en multipart avec une image JPEG de 10 ko → 200 `{ matches: [], similar: [≤ 6 cartes] }`.
  - Un fichier `text/plain` → 400. Un fichier de 6 Mo → 413.
- [ ] **Step 2 :** lancer les tests. Résultat attendu : FAIL.
- [ ] **Step 3 :** implémenter. Le mock renvoie `similar` à partir du catalogue classé, avec `country`/`city` passés en champs du formulaire. Ajouter le commentaire `// shortcut: pas de reconnaissance d'image, brancher un service de vision quand le catalogue est réel`. Utiliser `FileInterceptor` avec `limits.fileSize = 5 Mo` et vérifier la signature binaire (magic bytes) JPEG, PNG ou WebP.
- [ ] **Step 4 :** relancer les tests. Résultat attendu : PASS.

### Task 9: Envois d'images signés (Cloudinary)

**Files:**
- Create: `server/src/uploads/{uploads.controller,uploads.service,uploads.module}.ts`
- Modify: les DTO image des tâches 5 et 6, pour valider `publicId`.
- Test: `server/test/uploads.e2e-spec.ts`, `server/src/uploads/uploads.service.spec.ts`

**Interfaces:**
- Produces :
  - `UploadsService.sign(userId): { signature, timestamp, folder, apiKey, cloudName, allowedFormats: 'jpg,png,webp', maxBytes: 8388608 }`, avec `folder = ${CLOUDINARY_FOLDER}/u/${userId}` ;
  - le validateur `IsOwnImage`, qui refuse un `publicId` hors de `${CLOUDINARY_FOLDER}/` ou une `url` hors de `https://res.cloudinary.com/${cloudName}/`.

- [ ] **Step 1 : tests qui échouent.**
  - `POST /v1/uploads/signature` sans jeton → 401. Avec jeton → 200, et la signature est égale à `cloudinary.utils.api_sign_request({timestamp, folder, allowed_formats}, secret)`.
  - Créer un produit avec `images[0].url = 'https://evil.com/x.jpg'` → 400.
- [ ] **Step 2 :** lancer les tests. Résultat attendu : FAIL.
- [ ] **Step 3 :** implémenter.
- [ ] **Step 4 :** relancer les tests. Résultat attendu : PASS.

### Task 10: Conversations et messages (REST)

**Files:**
- Create: `server/src/conversations/{conversation.schema,message.schema,conversations.service,conversations.controller,conversations.module,conversation-member.guard,dto/*}.ts`, `server/src/realtime/events.ts`
- Test: `server/test/conversations.e2e-spec.ts`

**Interfaces:**
- Consumes : `ShopsService`, `ProductsService.findPublicById`.
- Produces :
  - `ConversationsService.open(clientId, shopId, productId): Promise<ConversationDoc>` ;
  - `ConversationsService.send(user, conversationId, text): Promise<MessageDoc>` ;
  - `ConversationsService.markRead(user, conversationId)` ;
  - `RealtimeEvents` (interface injectée sous le token `REALTIME`) avec `messageCreated(conv, msg, recipientUserIds: string[])` et `conversationUpdated(conv, userIds)`. En tâche 10, l'implémentation ne fait rien ; la tâche 11 la remplace.
  - Le côté d'un utilisateur se déduit ainsi : il est `client` si `conv.clientId == user.id`, et `shop` s'il est propriétaire de `conv.shopId`.

- [ ] **Step 1 : tests qui échouent.**
  - Un client fait `POST /v1/conversations {shopId, productId}` → 201. La conversation contient 1 message `type:'product'` avec un instantané `{id,name,image,price}`.
  - Le même appel une deuxième fois, avec un autre produit de la même boutique → 200, même conversation, et un 2e message `product`.
  - Boutique gérée (sans `ownerId`) → `409 { code:'shop_not_reachable_in_app' }`.
  - Le propriétaire qui écrit à sa propre boutique → `400 { code:'cannot_message_own_shop' }`.
  - Produit qui n'appartient pas à la boutique → 400.
  - `POST /conversations/:id/messages {text:'Bonjour, dispo ?'}` → 201, et `unread.shop` augmente de 1.
  - `text` vide, ou de 2001 caractères → 400.
  - Un tiers qui lit ou écrit dans la conversation → 403.
  - `GET /v1/conversations` :
    - vue client : la conversation, avec le nom et le logo de la boutique et `lastMessage` ;
    - vue propriétaire : la même conversation, avec le nom du client (`toPublic`, jamais son téléphone ni son email) ;
    - tri par `updatedAt` décroissant.
  - `GET /conversations/:id/messages?before=` → pages de 30, du plus récent au plus ancien.
  - `POST /:id/read` par la boutique → `unread.shop` passe à 0.
  - Le 31e message en 1 min → 429.
- [ ] **Step 2 :** lancer les tests. Résultat attendu : FAIL.
- [ ] **Step 3 :** implémenter. `open` fait un `findOneAndUpdate` avec `upsert` sur `{clientId, shopId}`. Une erreur `E11000` en cas d'appels simultanés déclenche une relecture. Les messages sont créés avant la mise à jour de `lastMessage`/`unread`, avec `$inc`.
- [ ] **Step 4 :** relancer les tests. Résultat attendu : PASS.

### Task 11: Temps réel (Socket.IO) + notifications (FCM)

**Files:**
- Create: `server/src/realtime/{chat.gateway,socket-realtime.service,realtime.module}.ts`, `server/src/notifications/{notifications.service,notifications.module}.ts`
- Test: `server/test/realtime.e2e-spec.ts` (client `socket.io-client`)

**Interfaces:**
- Consumes : le token `REALTIME` (tâche 10) et `UsersService` pour les `fcmTokens`.
- Produces :
  - le namespace `/chat`, avec `auth: { token: accessToken }` au handshake ;
  - les événements émis `message:new { conversationId, message }` et `conversation:updated { conversation }` ;
  - `NotificationsService.push(userIds, { title, body, data: { conversationId } })`, qui supprime les jetons FCM renvoyés comme `registration-token-not-registered`.

- [ ] **Step 1 : tests qui échouent** (`NotificationsService` remplacé par un faux).
  - Une connexion sans jeton, ou avec un jeton expiré, est refusée (`connect_error`).
  - Le propriétaire est connecté. Un client envoie un message via REST. Le socket du propriétaire reçoit `message:new` en moins de 1 s, et `push` n'est **pas** appelé.
  - Le propriétaire est déconnecté. Le même envoi appelle `push([ownerId], { title: <nom du client>, body: <début du texte ≤ 80 caractères> })`.
- [ ] **Step 2 :** lancer les tests. Résultat attendu : FAIL.
- [ ] **Step 3 :** implémenter.
  - À la connexion, le socket rejoint `user:<id>`.
  - « En ligne » se détermine par `server.in('user:<id>').fetchSockets()`, dont la longueur doit être > 0.
  - `firebase-admin` n'est initialisé que si `FIREBASE_SERVICE_ACCOUNT` est défini. Sinon le service journalise un avertissement unique et ne fait rien.
  - Le CORS Socket.IO est le même que celui de l'API.
- [ ] **Step 4 :** relancer les tests. Résultat attendu : PASS.

### Task 12: Back-office AdminJS

**Files:**
- Create: `server/src/admin/admin.module.ts`, `server/src/admin/resources.ts`, `server/src/admin/actions.ts`
- Test: `server/test/admin.e2e-spec.ts`

**Interfaces:**
- Consumes : les modèles Mongoose de toutes les tâches et `UsersService` pour les mots de passe.
- Produces : `/admin`, avec une connexion par email et mot de passe d'un utilisateur ayant le rôle `admin`, et une session cookie `httpOnly`, `secure` en production, `sameSite: 'lax'`, signée par `ADMIN_SESSION_SECRET`.

- [ ] **Step 1 : tests qui échouent.**
  - `GET /admin` sans session → redirection vers `/admin/login`.
  - Connexion par un utilisateur sans rôle admin → refus.
  - Connexion par un admin → 200 sur `/admin`.
  - L'action « Publier » sur une boutique `pending` la passe en `published`.
  - L'action « Réinitialiser le mot de passe » d'un utilisateur renvoie un mot de passe temporaire de 12 caractères, met `mustChangePassword: true` et révoque les refresh tokens.
  - L'action « Rendre autonome » sur une boutique gérée, avec un `ownerId` valide, met `managed: false` et donne le rôle `producer`.
- [ ] **Step 2 :** lancer les tests. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.**
  - Ressources : User (champs `passwordHash`, `fcmTokens` et `googleId` masqués), Shop, Product, Promo, Conversation (lecture seule).
  - AdminJS v7 est ESM-only : le charger par `await import('adminjs')` dans une factory de module, ou passer le build en ESM.
  - **Si l'intégration bloque plus d'une demi-journée :** remplacer par des pages HTML servies par Nest (`/admin`) qui couvrent les 3 actions ci-dessus et le CRUD Promo, avec les mêmes tests. Le signaler à l'utilisateur.
- [ ] **Step 4 :** relancer les tests. Résultat attendu : PASS.

### Task 13: Scripts seed et create-admin, vérification finale

**Files:**
- Create: `server/src/scripts/seed.ts`, `server/src/scripts/create-admin.ts`, `server/README.md`
- Modify: `server/package.json` (scripts `seed`, `create-admin`)
- Test: `server/test/seed.e2e-spec.ts`

- [ ] **Step 1 : test qui échoue.** `seed()` sur une base vide crée :
  - 8 produits publiés, issus du catalogue actuel de `lib/catalog.dart` (mêmes noms, likes, pays et villes) ;
  - 8 boutiques gérées publiées ;
  - 5 promos ;
  - 1 admin.

  Le relancer ne crée aucun doublon. Dans les boutiques, `whatsappPhone` est un numéro de test valide du pays, à remplacer par l'admin.
- [ ] **Step 2 :** lancer le test. Résultat attendu : FAIL.
- [ ] **Step 3 :** implémenter.
  - Les images du seed sont envoyées sur Cloudinary depuis `../assets/images/` si les clés sont présentes, et ignorées sinon. Les produits sans image restent alors en `draft`.
  - `create-admin` lit `ADMIN_EMAIL` et `ADMIN_PASSWORD`, et refuse un mot de passe faible.
  - Le README décrit la configuration Atlas :
    - un utilisateur DB limité à `readWrite` sur la base `mevoici` ;
    - un mot de passe de 32 caractères ou plus ;
    - accès réseau 0.0.0.0/0 (Render gratuit n'a pas d'IP fixe), avec la mise en garde de la spec §3.
  - Il décrit aussi les étapes Render (Blueprint `render.yaml`, variables d'environnement, `npm run create-admin` dans le Shell), Cloudinary, Firebase et Brevo.
- [ ] **Step 4 :** vérification complète : `cd server && npm run lint && npm run build && npm test && npm run test:e2e`. Résultat attendu : 0 erreur et tous les tests PASS.

---

## Suite

Le plan **App Flutter** (lot 5 de la spec, §8) est écrit après ce plan, contre l'API réelle. Il couvre :

- suppression de l'onboarding, client `dio` et catalogue API ;
- fiche produit + WhatsApp ;
- authentification ;
- messagerie ;
- espace producteur ;
- tests et goldens.
