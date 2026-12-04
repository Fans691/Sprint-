#!/usr/bin/env bash
# ============================================================
#  BUILD PATIENT (template utilisant le Framework)
# ============================================================

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
FRAMEWORK_DIR="$ROOT_DIR/../../Framework"

APP_NAME="patient"
TOMCAT_WEBAPPS_DIR="${TOMCAT_WEBAPPS_DIR:-/opt/tomcat/webapps}"
SRC_DIR="$ROOT_DIR/src/java"
WEB_DIR="$ROOT_DIR/src/webapps"
LIB="$ROOT_DIR/lib"
BUILD_DIR="$ROOT_DIR/build"
CLASSES_DIR="$BUILD_DIR/WEB-INF/classes"
LIB_DIR="$BUILD_DIR/WEB-INF/lib"

FRAMEWORK_JAR="$FRAMEWORK_DIR/build/WEB-INF/lib/Framework.jar"
FRAMEWORK_LIB="$FRAMEWORK_DIR/lib"

JAVA_MIN_VERSION=17

if [ ! -d "$TOMCAT_WEBAPPS_DIR" ]; then
    echo "ERREUR : dossier webapps de Tomcat introuvable : $TOMCAT_WEBAPPS_DIR" >&2
    exit 1
fi
if [ ! -w "$TOMCAT_WEBAPPS_DIR" ]; then
    echo "ERREUR : pas de permission d'ecriture dans $TOMCAT_WEBAPPS_DIR." >&2
    echo "Relancez le script avec un utilisateur autorise ou definissez TOMCAT_WEBAPPS_DIR." >&2
    exit 1
fi

echo
echo "==================================="
echo "Recherche du JDK $JAVA_MIN_VERSION+..."
echo "==================================="

java_major() {
    "$1/bin/javac" -version 2>&1 | sed -E 's/^javac ([0-9]+).*/\1/'
}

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

echo
echo "==================================="
echo "Verification du Framework..."
echo "==================================="

if [ ! -f "$FRAMEWORK_JAR" ]; then
    echo "Framework.jar introuvable. Construction du Framework..."
    (cd "$FRAMEWORK_DIR" && bash run.sh)
fi
echo "OK  Framework.jar"

echo
echo "==================================="
echo "Nettoyage..."
echo "==================================="

rm -rf "$BUILD_DIR"
mkdir -p "$CLASSES_DIR" "$LIB_DIR"

echo
echo "==================================="
echo "Compilation Java..."
echo "==================================="

CP="$FRAMEWORK_JAR:$FRAMEWORK_LIB/*"
if command -v cygpath >/dev/null 2>&1; then
    CP="$(cygpath -w "$FRAMEWORK_JAR");$(cygpath -w "$FRAMEWORK_LIB")\\*"
fi

mapfile -d '' sources < <(find "$SRC_DIR" -type f -name '*.java' -print0)
if ((${#sources[@]} == 0)); then
    echo "ERREUR : aucun fichier Java trouve dans $SRC_DIR." >&2
    exit 1
fi
"$JAVAC" -parameters -encoding UTF-8 --release "$JAVA_MIN_VERSION" \
    -cp "$CP" -d "$CLASSES_DIR" "${sources[@]}"

mkdir -p "$CLASSES_DIR/mg/itu/patient/qrcode"
cp "$ROOT_DIR/autonome/server.py" "$CLASSES_DIR/mg/itu/patient/qrcode/server.py"
mkdir -p "$CLASSES_DIR/mg/itu/patient/qrcode/vendor"
cp -a "$ROOT_DIR/autonome/vendor/qrcode" "$CLASSES_DIR/mg/itu/patient/qrcode/vendor/"

echo
echo "==================================="
echo "Copie des ressources Web..."
echo "==================================="

if [ -d "$WEB_DIR" ]; then
    cp -a "$WEB_DIR"/. "$BUILD_DIR/"
fi

echo
echo "==================================="
echo "Copie du Framework.jar..."
echo "==================================="

cp "$FRAMEWORK_JAR" "$LIB_DIR/"
echo "OK  Framework.jar -> WEB-INF/lib/"

echo
echo "==================================="
echo "Creation du WAR..."
echo "==================================="

WAR_PATH="$ROOT_DIR/$APP_NAME.war"
"$JAR" cf "$WAR_PATH" -C "$BUILD_DIR" .
echo "WAR cree : $WAR_PATH"

echo
echo "==================================="
echo "Deploiement dans Tomcat..."
echo "==================================="

cp -f "$WAR_PATH" "$TOMCAT_WEBAPPS_DIR/$APP_NAME.war"
echo "Application deployee : $TOMCAT_WEBAPPS_DIR/$APP_NAME.war"
echo "URL : http://localhost:8080/$APP_NAME/patients"

echo
echo "==================================="
echo "BUILD TERMINE"
echo "==================================="
