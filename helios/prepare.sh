#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for dir in dragon-service killer-service; do
  [[ -f "$dir/docker/server.p12" && -f "$dir/docker/server.crt" ]] || { echo "Нет $dir/docker/server.p12 или server.crt"; exit 1; }
done
mkdir -p helios/build

docker build --platform linux/amd64 -t soa/dragon-service:latest ./dragon-service
docker build --platform linux/amd64 -t soa/killer-service:latest ./killer-service

extract() { 
  local cid
  cid="$(docker create --platform linux/amd64 "$1")"
  docker cp "$cid:$2" "$3"
  docker rm "$cid" >/dev/null
}
extract soa/dragon-service:latest /opt/jboss/wildfly/standalone/deployments/dragon-service.war helios/build/dragon-service.war
extract soa/killer-service:latest /opt/payara/deployments/killer-service.war helios/build/killer-service.war


rm -f helios/build/truststore.p12
docker run --rm -v "$PWD/helios/build":/w -v "$PWD/dragon-service/docker/server.crt":/in/server.crt:ro -w /w \
  eclipse-temurin:17-jdk keytool -importcert -noprompt -alias soa -file /in/server.crt \
  -keystore truststore.p12 -storetype PKCS12 -storepass changeit

ls -lh helios/build
