#!/usr/bin/env bash
# Exporte le simulateur en Web (WASM) et le déploie sur le serveur web
# derrière le conteneur web-pwa → https://funiculaire.giff.re (PWA iPad).
#
# Prérequis :
#   - Godot 4.6.1 (GODOT_BIN, sinon « godot » du PATH)
#   - WEB_ROOT : dossier servi ; réglages locaux facultatifs dans deploy_web.local (non versé)
#   - templates web : ~/.local/share/godot/export_templates/4.6.1.stable/
# Le variant "nothreads" est utilisé → aucun en-tête COOP/COEP requis.
set -euo pipefail

SIM_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
# (un WEB_ROOT donné à la commande l'emporte sur le réglage local : sinon un
# déploiement d'essai partait sur la PWA en service)
WEB_ROOT_DEMANDE="${WEB_ROOT:-}"
[ -f "$SIM_DIR/deploy_web.local" ] && . "$SIM_DIR/deploy_web.local"
[ -n "$WEB_ROOT_DEMANDE" ] && WEB_ROOT="$WEB_ROOT_DEMANDE"
GODOT="${GODOT_BIN:-godot}"
WEB_ROOT="${WEB_ROOT:-/srv/www/funiculaire}"

echo "→ Import des ressources…"
"$GODOT" --headless --path "$SIM_DIR/godot_project" --import >/dev/null 2>&1 || true

# Tampon de build : ecrit la date/heure dans PNConstants.BUILD_TAG le temps
# de l export (affiche sur l ecran de choix du scenario), puis remis a "dev"
# pour ne pas salir le depot. Sert a verifier d un coup d oeil que la PWA ne
# tourne pas sur une vieille copie du service worker.
CONST_GD="$SIM_DIR/godot_project/scripts/constants.gd"
BUILD_STAMP=$(date +"%Y-%m-%d %H:%M")
restore_build_tag() {
    [ "${MODULE_WEB:-0}" = "1" ] && sed -i '/^name="Web"/,/^\[preset.3\]/s/^variant\/extensions_support=true/variant\/extensions_support=false/' "$SIM_DIR/godot_project/export_presets.cfg"
    sed -i 's|^const BUILD_TAG: String = .*|const BUILD_TAG: String = "dev"|' "$CONST_GD"
    sed -i 's|^const VERSION_APP: String = .*|const VERSION_APP: String = "dev"|' "$CONST_GD"
}
trap restore_build_tag EXIT
sed -i "s|^const BUILD_TAG: String = .*|const BUILD_TAG: String = \"$BUILD_STAMP\"|" "$CONST_GD"
# version affichée dans le titre du HUD
sed -i "s|^const VERSION_APP: String = .*|const VERSION_APP: String = \"$(tr -d ' \r\n' < "$SIM_DIR/VERSION")\"|" "$CONST_GD"
# module C++ (gdextension/) pour le web : compilé par la CI (Emscripten de
# Godot) ; on reprend celui de la dernière construction réussie de ce commit.
# Sans lui, la PWA s'exporte sans module (boucle GDScript) : le .gdextension
# est mis de côté le temps de l'export.
WASM="$SIM_DIR/godot_project/bin/libperce_neige.web.template_release.wasm32.nothreads.wasm"
GDEXT="$SIM_DIR/godot_project/bin/perce_neige.gdextension"
# PWA en service : sans module tant que MODULE_WEB=1 n'est pas demandé (l'essai
# du 27/10/2026 sur iPad : 5 ms de scripts sur 37, le module n'y change presque
# rien, et il remplace le moteur web) — essai : MODULE_WEB=1 WEB_ROOT=…/essai
if [ "${MODULE_WEB:-0}" != "1" ]; then
    rm -f "$SIM_DIR"/godot_project/bin/libperce_neige.web.*
fi
# Le moteur à modules (dlink) n'est livré que pour un essai avec module : il pèse
# 5,5 Mo de JavaScript et 41 Mo de wasm, contre 0,3 et 38 Mo.
PRESETS="$SIM_DIR/godot_project/export_presets.cfg"
if [ "${MODULE_WEB:-0}" = "1" ]; then
    sed -i '/^name="Web"/,/^\[preset.3\]/s/^variant\/extensions_support=false/variant\/extensions_support=true/' "$PRESETS"
fi
if [ "${MODULE_WEB:-0}" = "1" ] && [ ! -f "$WASM" ] && command -v gh >/dev/null 2>&1; then
    SHA=$(git -C "$SIM_DIR" rev-parse HEAD)
    RUN=$(gh run list -R ARP273-ROSE/perce-neige-sim --workflow build.yml --commit "$SHA" --status success \
          --json databaseId -q '.[0].databaseId' 2>/dev/null || true)
    if [ -n "$RUN" ]; then
        gh run download "$RUN" -R ARP273-ROSE/perce-neige-sim -n gdext-web -D "$SIM_DIR/godot_project/bin" >/dev/null 2>&1 || true
    fi
fi
if [ ! -f "$WASM" ]; then
    echo "  (module C++ web absent : PWA sans module)"
    mv "$GDEXT" "$GDEXT.hors_export"
    # (Godot efface .godot/extension_list.cfg quand le .gdextension manque : sans ce rappel, le module
    # C++ restait débranché après chaque déploiement, bancs compris)
    remettre_gdext() {
        mv "$GDEXT.hors_export" "$GDEXT" 2>/dev/null || true
        printf 'res://bin/perce_neige.gdextension\n' > "$SIM_DIR/godot_project/.godot/extension_list.cfg"
        restore_build_tag
    }
    trap remettre_gdext EXIT
else
    echo "  module C++ web : $(basename "$WASM")"
fi
echo "→ Export Web…"
rm -rf "$SIM_DIR/build/web"
mkdir -p "$SIM_DIR/build/web"
"$GODOT" --headless --path "$SIM_DIR/godot_project" \
    --export-release "Web" 2>&1 | grep -viE "fontconfig|get_system_font" | tail -2

test -f "$SIM_DIR/build/web/index.wasm" || { echo "ERREUR : export Web échoué"; exit 1; }
# Présentation directe dans le canvas, sans recopie hors écran (cf. web_patch.py)
python3 "$SIM_DIR/web_patch.py" "$SIM_DIR/build/web/index.js"
# Version dans le hook de rapport d'erreurs (X-App: funiculaire-pwa/<version>)
sed -i "s/__PN_VERSION__/$(tr -d ' \r\n' < "$SIM_DIR/VERSION")/g" "$SIM_DIR/build/web/index.html"

echo "→ Déploiement vers $WEB_ROOT (uid 33)…"
mkdir -p "$WEB_ROOT"
# reste d'un moteur à modules : le service worker ne doit plus le voir
[ -f "$SIM_DIR/build/web/index.side.wasm" ] || rm -f "$WEB_ROOT/index.side.wasm"
cp "$SIM_DIR"/build/web/* "$WEB_ROOT/"
# En-têtes de cache : sans eux Cloudflare garde l'export 4 h et il faut
# purger à la main après chaque déploiement (cf. commentaires du fichier).
cp "$SIM_DIR/deploy_web.htaccess" "$WEB_ROOT/.htaccess"
# musiques des gares (hors dépôt : sons/musique/ n'existe que sur le NAS et le PC)
if ls "$SIM_DIR"/sons/musique/*.mp3 >/dev/null 2>&1; then
    mkdir -p "$WEB_ROOT/musique"
    cp "$SIM_DIR"/sons/musique/*.mp3 "$WEB_ROOT/musique/"
fi
# lignes cuites « loin » (hors dépôt, écrites par cuisson_ligne.gd) : sans elles, seuils habituels
if [ -n "${CUITES_WEB:-}" ] && ls "$CUITES_WEB"/*.web.cuit >/dev/null 2>&1; then
    rm -rf "$WEB_ROOT/cuites"
    mkdir -p "$WEB_ROOT/cuites"
    cp "$CUITES_WEB"/*.web.cuit "$WEB_ROOT/cuites/"
fi
chown -R 33:33 "$WEB_ROOT"

echo "✓ Déployé. https://funiculaire.giff.re ($(du -sh "$WEB_ROOT" | cut -f1))"
echo "  (rappel : le sous-domaine doit exister côté Cloudflare Tunnel)"
