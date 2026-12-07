# TODO : reproduire le système QR code patient + message broker RabbitMQ

Ce document décrit, étape par étape, comment reconstruire ce système dans un autre projet.
Il s'adresse à une nouvelle session de Claude Code.

- Il ne dépend **ni du système d'exploitation, ni des chemins de cette machine**.
  Chaque chemin, port ou URL est un **paramètre de configuration** à adapter au projet cible.
- L'application web cible utilise un **framework MVC Java similaire** (contrôleurs annotés, routes,
  vues, endpoint JSON) mais **pas le même**. Il faut donc adapter les étapes « application »
  aux conventions de ce framework, en lisant d'abord son code et sa documentation.

Architecture à obtenir :

```
Navigateur ─► Application web Java (CRUD Patient) ─► Base de données
                 │ après l'enregistrement en base (après le commit)
                 ▼
           Producteur RabbitMQ (Java)
                 │ message JSON persistant
                 ▼
           RabbitMQ : exchange "hopital.patients" (direct)
                 ─► file "patient.qrcode" (clé de routage "patient.qrcode")
                 │
                 ▼
           Consommateur RabbitMQ (Python, programme autonome)
                 écrit  <CDN_DIR>/patients/{id}/qrcode/{id}-qrcode.jpg
                 et     <CDN_DIR>/patients/{id}/index.html (fiche statique)
                 │
                 ▼
           Serveur web statique (CDN) : <CDN_URL>/patient/{id} ─► fiche du patient
```

Principe à expliquer à l'utilisateur (analogie du restaurant) :

| Restaurant | Ce système |
|---|---|
| Le serveur | Le producteur Java |
| Le ticket de commande | Le message JSON |
| Le comptoir à tickets | La file `patient.qrcode` |
| Le cuisinier | Le consommateur Python |
| Le plat | Le QR code |

**Le producteur et le consommateur ne se connaissent pas** : ils ne communiquent que par RabbitMQ.

---

## Règles générales

- [ ] Répondre en **français**.
- [ ] Commits Git **sans aucune mention de Claude** : pas de `Co-Authored-By`, ni de « Generated with ».
- [ ] Travailler sur la branche indiquée par l'utilisateur. Ne pas modifier les autres branches
      et ne pas pousser sans son accord.
- [ ] Ne rien supposer sur les chemins : regrouper les valeurs modifiables dans une configuration
      (fichier de propriétés, variables d'environnement ou constantes en tête de fichier).

---

## Étape 0 : vérifier les technologies et **installer ce qui manque**

Avant de coder, vérifier chaque élément du tableau. **Si une technologie ou une dépendance est
introuvable, l'installer** avec le gestionnaire de paquets du système (par exemple `apt`, `dnf` ou
`pacman` sous Linux), ou avec l'outil de build du projet (Maven, Gradle, pip). Il faut ensuite
la vérifier de nouveau avant de continuer. Si l'installation demande des droits administrateur
(sudo), donner la commande à l'utilisateur.

| Élément | Vérification | Si absent |
|---|---|---|
| JDK 17+ (21 recommandé) | `java -version`, `javac -version` | installer un OpenJDK 21 |
| Conteneur de servlets / serveur de l'application | selon le framework (Tomcat 10+, etc.) | installer la version exigée par le framework |
| Base de données (MySQL / MariaDB) | `mysql --version`, connexion au serveur | installer et démarrer le serveur |
| Python 3.10+ et venv | `python3 --version`, `python3 -m venv --help` | installer `python3` et son module venv |
| RabbitMQ (+ Erlang) | service actif, port **5672** ouvert | installer `rabbitmq-server` et le démarrer |
| Interface web de RabbitMQ | `curl -u guest:guest http://localhost:15672/api/overview` | `rabbitmq-plugins enable rabbitmq_management` |
| Serveur web statique (CDN) | `curl <CDN_URL>/` | installer Apache (avec `mod_rewrite`) ou Nginx |

Dépendances de code à ajouter si elles sont absentes :

- **Java** (Maven/Gradle, ou jars dans `WEB-INF/lib`) :
  - `com.rabbitmq:amqp-client:5.38.0`, qui a besoin de `org.slf4j:slf4j-api` ;
  - `com.fasterxml.jackson.core:jackson-databind` pour produire le JSON ;
  - la couche d'accès aux données déjà utilisée par le projet (JPA/Hibernate, JDBC, etc.).
- **Python** (`requirements.txt`, installé dans un venv) :
  ```
  qrcode[pil]>=8.0
  opencv-python-headless>=4.10
  numpy>=2.0
  pika>=1.3,<2
  ```

Remarque : le compte `guest`/`guest` de RabbitMQ ne fonctionne qu'en localhost. Si RabbitMQ tourne
sur une autre machine, créer un utilisateur dédié (`rabbitmqctl add_user`, puis `set_permissions`).

---

## Étape 1 : CRUD Patient dans l'application Java

À adapter aux conventions du framework cible (annotations, liaison des paramètres, vues).

- [ ] Créer la table `patients` :
  - `id` (clé auto-incrémentée), `nom`, `prenom` ;
  - `date_naissance DATE`, `sexe` (M ou F), `email` (UNIQUE, optionnel).
- [ ] Créer l'entité ou le modèle `Patient` (id, nom, prenom, dateNaissance, sexe, email).
      Vérifier quels types de date le framework sait lier depuis un formulaire au format `yyyy-MM-dd`.
- [ ] Créer la couche d'accès aux données : liste triée par nom, recherche par nom ou prénom,
      recherche par email.
- [ ] Créer le service `PatientService` :
  - méthodes `findAll`, `search(q)`, `findById`, `save` (validation puis enregistrement), `deleteById` ;
  - validation : nom et prénom obligatoires ; date obligatoire et pas dans le futur ; sexe M ou F ;
    email unique, avec un message d'erreur clair.
- [ ] Créer les routes du contrôleur :
  - liste avec recherche (`GET /patients?q=`) ;
  - formulaire d'ajout ou de modification (`GET /patient-form?id=`) ;
  - enregistrement (`POST /patient-save`) : en cas d'erreur, réafficher le formulaire avec le message ;
  - fiche détaillée (`GET /patient-fiche?id=`) ;
  - suppression (`POST /patient-delete`) ;
  - **API JSON** (`GET /api/patients`) : liste des patients, utilisée par le mode de vérification de l'étape 3.
- [ ] Créer les vues : liste, formulaire, fiche. Encoder toutes les pages en UTF-8, car les accents
      sont présents (« Féminin », « Prénom »).

---

## Étape 2 : serveur web statique (CDN) pour les QR codes

Paramètres :
- `CDN_DIR` : dossier racine servi ;
- `CDN_URL` : son URL, par exemple `http://localhost:7777`.

- [ ] Configurer un hôte virtuel dont la racine de documents est `CDN_DIR`, avec la réécriture d'URL activée.
- [ ] Choisir un port que les navigateurs ne bloquent pas. Le port 77, par exemple, est refusé par
      Chrome et Edge avec l'erreur `ERR_UNSAFE_PORT`. 7777 convient.
- [ ] Ajouter une règle de réécriture pour que le lien encodé dans le QR affiche la fiche statique.
      Avec Apache, le script Python ajoute ce bloc dans `CDN_DIR/.htaccess` (`AllowOverride All`
      est alors nécessaire) :
      ```apache
      # --- Autonome QR patients (debut) ---
      RewriteEngine On
      RewriteBase /
      RewriteRule ^patient/([0-9]+)/?$ patients/$1/index.html [L]
      # --- Autonome QR patients (fin) ---
      ```
      Avec Nginx, l'équivalent est `rewrite ^/patient/([0-9]+)/?$ /patients/$1/index.html last;`.
- [ ] Donner au compte qui exécute le consommateur Python le **droit d'écriture** sur `CDN_DIR`.
- [ ] Le serveur sert les nouveaux fichiers dès qu'ils apparaissent : aucun redémarrage n'est
      nécessaire à chaque QR. Il ne faut le redémarrer qu'après une modification de sa configuration.

---

## Étape 3 : module Python de génération et de vérification des QR (`qrcode_patients.py`)

Ce module est réutilisé par le consommateur. Il peut aussi fonctionner seul, en mode vérification.

- [ ] Constantes, modifiables par des options en ligne de commande :
  - `API_URL` : URL de l'API JSON de l'étape 1 ;
  - `CDN_DIR` ;
  - `QR_LINK = "<CDN_URL>/patient/{id}"` ;
  - le bloc `.htaccess` délimité par les marqueurs `HTACCESS_DEBUT` et `HTACCESS_FIN`.
- [ ] `@dataclass Patient(id, nom, prenom, date_naissance, sexe, email)` et la méthode
      `Patient.depuis_json(d)`, qui lit les clés `id`, `nom`, `prenom`, `dateNaissance`, `sexe` et `email`.
- [ ] `_convertir_date(valeur)` accepte deux formats :
  - un entier, interprété comme des millisecondes epoch (format par défaut de Jackson pour `java.util.Date`),
    converti en heure locale ;
  - une chaîne ISO `AAAA-MM-JJ`.
- [ ] `recuperer_patients(api_url)` : appel avec `urllib` (timeout 15 s), qui lève `ApiErreur` en cas d'échec.
- [ ] `chemin_qrcode(cdn, id)` renvoie `cdn/patients/{id}/qrcode/{id}-qrcode.jpg`.
- [ ] `generer_qrcode(lien, fichier)` : appeler
      `qrcode.QRCode(error_correction=ERROR_CORRECT_M, box_size=10, border=4)`, convertir l'image en RGB
      et l'enregistrer en JPEG de qualité 95. Créer les dossiers parents.
- [ ] `lire_qrcode(fichier)` : lire avec `np.fromfile` puis `cv2.imdecode(..., IMREAD_GRAYSCALE)`.
      Décoder avec `cv2.QRCodeDetector().detectAndDecode` ; en cas d'échec, refaire un essai après
      un seuillage Otsu (les artefacts JPEG peuvent gêner le décodage).
- [ ] `verifier_patient(patient, cdn, modele_lien, force, cache=None) -> (statut, detail)` :
  - QR absent → `CREE` ;
  - QR illisible ou mauvais lien → `REGENERE` ;
  - QR correct → `OK` ;
  - **après chaque génération, relire le QR** ; s'il ne contient pas le bon lien → `ERREUR` ;
  - le cache optionnel `(mtime, taille)` évite de redécoder les fichiers qui n'ont pas changé.
- [ ] `generer_fiche(patient, cdn) -> bool` : écrire `cdn/patients/{id}/index.html` (avec `html.escape`
      et l'image du QR) **seulement si le contenu a changé**.
- [ ] `installer_htaccess(cdn)` : ajouter le bloc s'il est absent, sans jamais écraser un fichier existant.
- [ ] `verifier_droits_ecriture(cdn)` : en cas d'erreur de permission, arrêter avec un message clair
      qui indique comment donner les droits.
- [ ] `main()` : options `--api`, `--cdn`, `--lien`, `--force` (tout régénérer) et `--nettoyer`
      (supprimer les dossiers des patients absents de l'API). Le programme fait un passage complet
      puis s'arrête ; le code retour vaut 1 en cas d'erreur.
- [ ] Ajouter un script de lancement qui crée le venv s'il est absent, installe `requirements.txt` si un
      import échoue (avec `pip install --retries 10 --timeout 60`, car le téléchargement d'OpenCV est
      volumineux), puis lance le script.

---

## Étape 4 : afficher le QR dans la fiche de l'application

- [ ] Rendre `CDN_URL` configurable (paramètre de contexte, propriété, etc.).
- [ ] Dans la vue « fiche », afficher `<img src="<CDN_URL>/patients/{id}/qrcode/{id}-qrcode.jpg">`.
- [ ] Le QR est créé de façon asynchrone, une fraction de seconde après l'enregistrement. Il faut donc
      un `onerror` JavaScript qui réessaie 10 fois toutes les 2 s, avec un paramètre anti-cache
      `?t=Date.now()` :
  - pendant les essais, afficher « Génération du QR code en cours… » ;
  - après le dernier essai, afficher « QR code indisponible » en indiquant de vérifier RabbitMQ,
    le consommateur et le serveur CDN.

---

## Étape 5 : producteur RabbitMQ (Java)

- [ ] Créer une classe `PatientProducer`, gérée par le conteneur d'injection du projet s'il en existe
      un (sinon un singleton). Elle a besoin d'une méthode de fermeture appelée à l'arrêt de l'application.
- [ ] Paramètres configurables :
  - `host=localhost`, `port=5672`, `username`/`password=guest`, `virtualHost=/` ;
  - `exchange=hopital.patients`, `queue=patient.qrcode`, `routingKey=patient.qrcode`.
- [ ] Constantes d'action : `CREE`, `MODIFIE`, `SUPPRIME`.
- [ ] `public synchronized boolean publier(String action, Long id, Patient patient)` :
  - **corps JSON** construit avec Jackson à partir d'une `LinkedHashMap` :
    ```json
    {"action":"CREE","id":12,"nom":"...","prenom":"...","dateNaissance":"2001-02-03",
     "sexe":"M","email":"...","envoyeLe":"2026-12-03T17:00:00Z"}
    ```
    La date est au format `yyyy-MM-dd`. Pour `SUPPRIME`, le corps ne contient que `action`, `id` et `envoyeLe`.
    **Le message contient toutes les données utiles** : le consommateur n'a pas besoin d'appeler l'API.
  - **propriétés** : `contentType("application/json")`, `contentEncoding("UTF-8")`, `deliveryMode(2)`
    (message persistant), `messageId(UUID)`, `type(action)`, `appId(...)`, `timestamp(new Date())` ;
  - publier avec `channel.basicPublish(exchange, routingKey, props, corps)`, puis attendre
    `channel.waitForConfirmsOrDie(5000)` (confirmation par le broker) ;
  - en cas d'exception : journaliser « message NON envoyé », fermer la connexion et renvoyer `false`.
    **L'enregistrement du patient ne doit jamais échouer à cause de RabbitMQ.**
- [ ] Méthode privée `canal()`, qui crée la connexion à la demande :
  - `ConnectionFactory` avec `setConnectionTimeout(3000)` et `setAutomaticRecoveryEnabled(false)`
    (on reconnecte simplement au prochain envoi) ;
  - `newConnection("hello-producteur-patients")` : ce nom est celui affiché dans l'onglet Connections ;
  - `createChannel()`, `exchangeDeclare(exchange, BuiltinExchangeType.DIRECT, true)`,
    `queueDeclare(queue, true, false, false, null)`, `queueBind(queue, exchange, routingKey)` et
    `confirmSelect()`. Ces déclarations sont idempotentes et sont aussi faites par le consommateur :
    l'ordre de démarrage n'a donc pas d'importance.
- [ ] Dans `PatientService` :
  - `save()` : noter si c'est une création (`id == null`), enregistrer, puis publier `CREE` ou `MODIFIE`
    avec le patient enregistré, qui possède maintenant son id ;
  - `deleteById()` : publier `SUPPRIME` avec l'id ;
  - **publier uniquement après le commit** de la transaction. Avec Spring :
    ```java
    if (TransactionSynchronizationManager.isSynchronizationActive()) {
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override public void afterCommit() { producer.publier(action, id, patient); }
        });
    } else {
        producer.publier(action, id, patient);
    }
    ```
    Sans Spring, appeler `publier` juste après le commit réussi.
  - Le producteur doit être optionnel : s'il est absent, l'application fonctionne sans messages.

---

## Étape 6 : consommateur RabbitMQ (Python, `consommateur_rabbitmq.py`)

- [ ] Importer `pika` et `pika.exceptions.AMQPError`, ainsi que `qrcode_patients as qp` pour réutiliser
      `Patient.depuis_json`, `verifier_patient`, `generer_fiche`, `installer_htaccess` et
      `verifier_droits_ecriture`.
- [ ] Constantes, identiques à celles du côté Java et modifiables par options :
  - `HOTE`, `PORT=5672`, `UTILISATEUR`, `MOT_DE_PASSE`, `VHOST="/"` ;
  - `EXCHANGE="hopital.patients"`, `FILE="patient.qrcode"`, `CLE_ROUTAGE="patient.qrcode"`.
- [ ] Masquer l'avertissement de dépréciation de pika 1.5 :
      `warnings.filterwarnings("ignore", message="BlockingConnection is deprecated", category=DeprecationWarning)`.
- [ ] `declarer(canal, args)` : `exchange_declare(type direct, durable=True)`, `queue_declare(durable=True)`
      et `queue_bind`.
- [ ] `traiter(message, cdn, modele_lien) -> (etiquette, detail)` :
  - `SUPPRIME` → supprimer le dossier `cdn/patients/{id}` ;
  - `CREE` ou `MODIFIE` → appeler `qp.Patient.depuis_json(message)` puis `qp.verifier_patient(force=False)` ;
    si le résultat est `ERREUR`, lever une exception ; sinon appeler `qp.generer_fiche` ;
  - toute autre action → `ValueError`.
- [ ] `on_message(canal, methode, proprietes, corps)` :
  1. JSON invalide ou `id` absent : `basic_reject(requeue=False)` et log `[REJETE]`.
     Renvoyer ce message dans la file ne changerait rien.
  2. Exception pendant le traitement : `basic_nack(requeue=not methode.redelivered)`, soit une seule
     nouvelle tentative, et log `[ERREUR]`.
  3. Succès : **`basic_ack` seulement une fois le QR écrit sur le disque**, puis afficher
     `HH:MM:SS [CREE] patient 15 Nom Prenom : QR CREE, fiche mise a jour`.
- [ ] Boucle `consommer()` :
  - `pika.ConnectionParameters(..., heartbeat=60, client_properties={"connection_name": "autonome-consommateur-qrcode"})` ;
  - `BlockingConnection`, puis `declarer` ;
  - compter les messages en attente avec `queue_declare(passive=True).method.message_count`,
    **avant** `basic_consume` (sinon le premier message est déjà livré et le compte est faux) ;
  - `basic_qos(prefetch_count=1)`, `basic_consume(auto_ack=False)`, puis `start_consuming()` ;
  - si `AMQPError` : afficher « RabbitMQ injoignable » une seule fois, puis réessayer toutes les 5 s ;
  - si Ctrl+C : fermer proprement et afficher « Consommateur arrete. ».
- [ ] `main()` :
  - vérifier les droits d'écriture, installer le `.htaccess` ;
  - **instance unique** : `socket.bind(("127.0.0.1", <port libre>))` ; si le port est déjà pris,
    afficher « Un consommateur est deja lance » et quitter ;
  - lancer `consommer()`.
- [ ] Ajouter un script de lancement du consommateur qui réutilise le même venv que l'étape 3.

---

## Étape 7 : script de lancement global

Script du projet, au format adapté au système (par exemple `run.sh`). Toutes les valeurs sont en tête du script.

1. Compiler l'application et produire le livrable (WAR ou autre), selon l'outil de build du projet.
2. Démarrer la base de données si nécessaire, puis exécuter le script SQL de création.
3. Vérifier que RabbitMQ écoute sur 5672. S'il est absent, afficher un **avertissement** sans bloquer :
   les patients seront enregistrés, mais sans QR.
4. Déployer l'application et démarrer le serveur, puis attendre que la page des patients réponde.
5. Lancer le consommateur Python dans une fenêtre ou un processus séparé, sauf si une option le désactive.
6. Afficher les URL : application, API JSON, interface RabbitMQ (`http://localhost:15672`) et CDN.

---

## Étape 8 : tests de bout en bout (à exécuter et à montrer à l'utilisateur)

Lancer le consommateur depuis un script de test (`subprocess`) pour récupérer sa sortie. Interroger
l'API de gestion RabbitMQ à l'adresse `http://localhost:15672/api/queues/%2F/patient.qrcode`
(authentification basique).

- [ ] Le consommateur est connecté : `consumers == 1`, et la connexion `autonome-consommateur-qrcode`
      apparaît dans `/api/connections`.
- [ ] La liaison existe : `/api/queues/%2F/patient.qrcode/bindings` contient `hopital.patients → patient.qrcode`.
- [ ] **Création** d'un patient via le formulaire (POST) : le QR apparaît en moins d'une seconde, et
      `lire_qrcode` renvoie bien `<CDN_URL>/patient/{id}`.
- [ ] **Modification** : la fiche `index.html` contient le nouveau nom.
- [ ] **Consommateur arrêté**, puis création d'un patient : `messages_ready == 1` et aucun QR.
      Au redémarrage, le consommateur annonce « (1 message(s) en attente) » et le QR est créé.
- [ ] **Message invalide** publié via `POST /api/exchanges/%2F/hopital.patients/publish`
      (charge utile `"pas du json"`) : il est rejeté (`[REJETE]`) sans bloquer la file.
- [ ] **Deuxième instance** du consommateur : elle s'arrête aussitôt.
- [ ] **Suppression** : le dossier du patient est supprimé.
- [ ] **CDN** : `<CDN_URL>/patients/{id}/qrcode/{id}-qrcode.jpg` et `<CDN_URL>/patient/{id}` répondent 200.
- [ ] Supprimer ensuite les patients de test et leurs dossiers.
- [ ] Attention : l'interface RabbitMQ rafraîchit ses statistiques toutes les 5 s. Une valeur lue
      juste après une consommation peut donc ne pas être encore à jour.

---

## Étape 9 : expliquer à l'utilisateur comment observer RabbitMQ

- [ ] Ouvrir `http://localhost:15672` et se connecter avec `guest` / `guest`.
- [ ] Ce qu'il faut regarder :
  - **Connections** : la connexion du producteur Java apparaît après le premier patient, celle du
    consommateur Python dès son démarrage ;
  - **Exchanges** → `hopital.patients` (type direct) et sa liaison vers la file ;
  - **Queues** → `patient.qrcode` : Ready, Unacked, et le graphique **Message rates** (un pic vert
    « Consumer ack » apparaît à chaque patient).
- [ ] Le tableau affiche **Ready = 0** et **Get messages** répond « Queue is empty » : c'est normal,
      car le consommateur traite chaque message en moins d'une seconde. Pour voir un message :
  1. arrêter le consommateur (Ctrl+C dans sa fenêtre) ;
  2. créer un patient : Ready passe à 1 ;
  3. dans **Get messages**, choisir **Ack mode = « Nack message requeue true »**, puis cliquer sur
     Get Message(s) pour lire le JSON dans Payload. Ne pas choisir « Automatic ack », qui retirerait
     le message de la file ;
  4. relancer le consommateur : le message est traité et Ready revient à 0.
- [ ] Les messages sont aussi visibles en direct dans les logs :
  - côté Java : `[RabbitMQ] CREE patient 16 -> hopital.patients/patient.qrcode` ;
  - côté Python : `[CREE] patient 16 ... : QR CREE`.
- [ ] Démonstration de l'indépendance entre Java et Python : dans Exchanges → `hopital.patients` →
      Publish message, avec la clé `patient.qrcode` et la charge utile
      `{"action":"CREE","id":99,"nom":"Test","prenom":"Manuel","dateNaissance":"2000-01-01","sexe":"M"}`.
      Le QR du patient 99 est créé sans passer par Java. Pour nettoyer, publier `{"action":"SUPPRIME","id":99}`.
