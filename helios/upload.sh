#!/usr/bin/env bash
set -euo pipefail
LOGIN="${1:?Использование: $0 <логин на helios>}"
cd "$(dirname "$0")/.."
HOST="$LOGIN@se.ifmo.ru"
for f in helios/build/dragon-service.war helios/build/killer-service.war helios/build/truststore.p12 frontend/index.html; do
  [[ -f "$f" ]] || { echo "Нет $f (запусти ./helios/prepare.sh, фронтенд должен лежать в ./frontend)"; exit 1; }
done

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
umask 022
mkdir -p "$STAGE/run" "$STAGE/site"
cp helios/build/dragon-service.war helios/build/killer-service.war helios/build/truststore.p12 "$STAGE/run/"
cp dragon-service/docker/server.p12 dragon-service/docker/server.crt "$STAGE/run/"
cp helios/helios-side/*.sh helios/helios-side/env.sh.example "$STAGE/run/"

cp -R frontend/. "$STAGE/site/"
sed "s/USERNAME/$LOGIN/g" "$STAGE/site/config.helios.js" > "$STAGE/site/config.js"
rm -f "$STAGE/site/config.helios.js"
cp helios/web/api.php "$STAGE/site/api.php"
cp dragon-service/docker/server.crt "$STAGE/site/server.crt"   

ssh -p 2222 "$HOST" 'mkdir -p ~/soa2-run ~/public_html/soa2 && chmod 700 ~/soa2-run'
scp -P 2222 -r "$STAGE/run/." "$HOST:soa2-run/"
scp -P 2222 -r "$STAGE/site/." "$HOST:public_html/soa2/"
ssh -p 2222 "$HOST" 'chmod -R a+rX ~/public_html/soa2; chmod 600 ~/soa2-run/server.p12'
echo "Готово. Дальше на helios: cd ~/soa2-run && cp env.sh.example env.sh && vi env.sh && sh setup.sh && sh start.sh"
