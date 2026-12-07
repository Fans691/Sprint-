#!/usr/bin/env bash
# ============================================================
#  BUILD & DEPLOY - Application Patient
#  Compile, deploie, cree la base, lance le consommateur QR.
# ============================================================

set -euo pipefail

# ----- Configuration (a adapter) -----

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
FRAMEWORK_DIR="$ROOT_DIR/../../Framework"

APP_NAME="patient"
TOMCAT_HOME="${TOMCAT_HOME:-/opt/tomcat}"
TOMCAT_WEBAPPS_DIR="$TOMCAT_HOME/webapps"

DB_HOST="${PATIENT_DB_HOST:-localhost}"
DB_PORT="${PATIENT_DB_PORT:-3306}"
DB_NAME="${PATIENT_DB_NAME:-patient_db}"
DB_USER="${PATIENT_DB_USER:-patient}"
DB_PASSWORD="${PATIENT_DB_PASSWORD:-patient}"

CDN_DIR="${CDN_DIR:-/usr/local/CDN}"
CDN_URL="${CDN_URL:-http://localhost:7777}"
CDN_PORT=7777

RABBITMQ_PORT="${RABBITMQ_PORT:-5672}"

SKIP_CONSOMMATEUR="${SKIP_CONSOMMATEUR:-}"

SRC_DIR="$ROOT_DIR/src/java"
WEB_DIR="$ROOT_DIR/src/webapps"
LIB="$ROOT_DIR/lib"
BUILD_DIR="$ROOT_DIR/build"
CLASSES_DIR="$BUILD_DIR/WEB-INF/classes"
LIB_DIR="$BUILD_DIR/WEB-INF/lib"

FRAMEWORK_JAR="$FRAMEWORK_DIR/build/WEB-INF/lib/Framework.jar"
FRAMEWORK_LIB="$FRAMEWORK_DIR/lib"

JAVA_MIN_VERSION=17

# ----- Fonctions utilitaires -----

java_major() {
    "$1/bin/javac" -version 2>&1 | sed -E 's/^javac ([0-9]+).*/\1/'
}

wait_for_url() {
    local url="$1" max="$2" i=0
    while ! curl -sf -o /dev/null "$url" 2>/dev/null; do
        i=$((i+1))
        if [ "$i" -ge "$max" ]; then
            return 1
        fi
        sleep 1
    done
}

# ===================================================================
# 1. Recherche du JDK
# ===================================================================

echo
echo "==================================="
echo "1. Recherche du JDK $JAVA_MIN_VERSION+..."
echo "==================================="

JDK_HOME=""
for candidate in "${JAVA_HOME:-}" \
        "/c/Program Files/Eclipse Adoptium/"jdk-* \
        "/c/Program Files/Java/"jdk-* \
        "/c/Program Files/Microsoft/"jdk-* \
        /usr/lib/jvm/* \
        /Library/Java/JavaVirtualMachines/*/Contents/Home; do
    if [ -n "$candidate" ] && [ -x "$candidate/bin/javac" ] \
            && [ "$(java_major "$candidate")" -ge "$JAVA_MIN_VERSION" ] 2>/dev/null; then
        JDK_HOME="$candidate"
        break
    fi
done

if [ -z "$JDK_HOME" ]; then
    echo "ERREUR : aucun JDK $JAVA_MIN_VERSION+ trouve." >&2
    exit 1
fi

JAVAC="$JDK_HOME/bin/javac"
JAR="$JDK_HOME/bin/jar"
echo "JDK utilise : $JDK_HOME"

# ===================================================================
# 2. Verification du Framework
# ===================================================================

echo
echo "==================================="
echo "2. Verification du Framework..."
echo "==================================="

if [ ! -f "$FRAMEWORK_JAR" ]; then
    echo "Framework.jar introuvable. Construction du Framework..."
    (cd "$FRAMEWORK_DIR" && bash run.sh)
fi
echo "OK  Framework.jar"

# ===================================================================
# 3. Base de donnees
# ===================================================================

echo
echo "==================================="
echo "3. Base de donnees MySQL..."
echo "==================================="

if command -v mysql >/dev/null 2>&1; then
    if mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" -p"$DB_PASSWORD" "$DB_NAME" < /dev/null 2>/dev/null; then
        echo "Connexion OK. Execution du script SQL..."
        mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" -p"$DB_PASSWORD" < "$ROOT_DIR/sql/create.sql" 2>/dev/null || true
        echo "Base de donnees prete."
    else
        echo "AVERTISSEMENT : impossible de se connecter a MySQL."
        echo "Executez manuellement : mysql -u root < $ROOT_DIR/sql/create.sql"
    fi
else
    echo "AVERTISSEMENT : mysql n'est pas installe."
    echo "Installez MySQL et executez : mysql -u root < $ROOT_DIR/sql/create.sql"
fi

# ===================================================================
# 4. Compilation Java
# ===================================================================

echo
echo "==================================="
echo "4. Compilation Java..."
echo "==================================="

rm -rf "$BUILD_DIR"
mkdir -p "$CLASSES_DIR" "$LIB_DIR"

CP="$FRAMEWORK_JAR:$FRAMEWORK_LIB/*:$LIB/*"
if command -v cygpath >/dev/null 2>&1; then
    CP="$(cygpath -w "$FRAMEWORK_JAR");$(cygpath -w "$FRAMEWORK_LIB")\\*;$(cygpath -w "$LIB")\\*"
fi

mapfile -d '' sources < <(find "$SRC_DIR" -type f -name '*.java' -print0)
if ((${#sources[@]} == 0)); then
    echo "ERREUR : aucun fichier Java trouve dans $SRC_DIR." >&2
    exit 1
fi
"$JAVAC" -parameters -encoding UTF-8 --release "$JAVA_MIN_VERSION" \
    -cp "$CP" -d "$CLASSES_DIR" "${sources[@]}"

echo "Compilation OK."

# ===================================================================
# 5. Ressources et WAR
# ===================================================================

echo
echo "==================================="
echo "5. Creation du WAR..."
echo "==================================="

if [ -d "$WEB_DIR" ]; then
    cp -a "$WEB_DIR"/. "$BUILD_DIR/"
fi

cp "$FRAMEWORK_JAR" "$LIB_DIR/"
for jar in "$LIB/"*.jar; do
    [ -f "$jar" ] && cp "$jar" "$LIB_DIR/"
done

WAR_PATH="$ROOT_DIR/$APP_NAME.war"
"$JAR" cf "$WAR_PATH" -C "$BUILD_DIR" .
echo "WAR cree : $WAR_PATH"

# ===================================================================
# 6. Deploiement Tomcat
# ===================================================================

echo
echo "==================================="
echo "6. Deploiement dans Tomcat..."
echo "==================================="

if [ ! -d "$TOMCAT_WEBAPPS_DIR" ]; then
    echo "ERREUR : dossier webapps introuvable : $TOMCAT_WEBAPPS_DIR" >&2
    echo "Definissez TOMCAT_HOME ou TOMCAT_WEBAPPS_DIR." >&2
    exit 1
fi

cp -f "$WAR_PATH" "$TOMCAT_WEBAPPS_DIR/$APP_NAME.war"
echo "WAR deploye dans $TOMCAT_WEBAPPS_DIR/"

# Attendre que l'application reponde
APP_URL="http://localhost:8080/$APP_NAME/patients"
echo "Attente du demarrage de l'application..."
if wait_for_url "$APP_URL" 30; then
    echo "Application demarree."
else
    echo "AVERTISSEMENT : l'application ne repond pas encore sur $APP_URL"
    echo "Verifiez que Tomcat est demarre."
fi

# ===================================================================
# 7. Verification RabbitMQ
# ===================================================================

echo
echo "==================================="
echo "7. Verification de RabbitMQ..."
echo "==================================="

if nc -z localhost "$RABBITMQ_PORT" 2>/dev/null; then
    echo "RabbitMQ ecoute sur le port $RABBITMQ_PORT."
else
    echo "AVERTISSEMENT : RabbitMQ n'ecoute pas sur le port $RABBITMQ_PORT."
    echo "Les patients seront enregistres mais les QR codes ne seront pas generes."
    echo "Installez et demarrez RabbitMQ pour activer la generation automatique."
fi

# ===================================================================
# 8. Consommateur Python
# ===================================================================

echo
echo "==================================="
echo "8. Consommateur Python..."
echo "==================================="

if [ -n "$SKIP_CONSOMMATEUR" ]; then
    echo "Consommateur desactive (SKIP_CONSOMMATEUR est defini)."
else
    if nc -z localhost "$RABBITMQ_PORT" 2>/dev/null; then
        CONSOMMATEUR="$ROOT_DIR/autonome/lancer-consommateur.sh"
        if [ -x "$CONSOMMATEUR" ]; then
            echo "Lancement du consommateur en arriere-plan..."
            nohup bash "$CONSOMMATEUR" --cdn "$CDN_DIR" --lien "$CDN_URL/patient/{id}" \
                > "$ROOT_DIR/consommateur.log" 2>&1 &
            CONS_PID=$!
            echo "Consommateur lance (PID $CONS_PID). Logs : $ROOT_DIR/consommateur.log"
        else
            echo "AVERTISSEMENT : script consommateur introuvable."
        fi
    else
        echo "RabbitMQ absent : le consommateur n'est pas lance."
    fi
fi

# ===================================================================
# Resume
# ===================================================================

echo
echo "==================================="
echo "BUILD TERMINE"
echo "==================================="
echo
echo "  Application : http://localhost:8080/$APP_NAME/patients"
echo "  API JSON    : http://localhost:8080/$APP_NAME/api/patients"
echo "  RabbitMQ    : http://localhost:15672"
echo "  CDN         : $CDN_URL"
echo
