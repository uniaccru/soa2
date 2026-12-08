#!/bin/sh
set -eu
cd "$(dirname "$0")"
RUN="$(pwd)"
UID_NOW="$(id -u)"
unset _JAVA_OPTIONS || true   
export JAVA_TOOL_OPTIONS="-Xms32m -Xmx256m -XX:MaxMetaspaceSize=192m -XX:CompressedClassSpaceSize=128m -XX:ReservedCodeCacheSize=64m"  
mkdir -p "$RUN/logs"

if pgrep -u "$UID_NOW" -f "$RUN/wildfly" >/dev/null 2>&1; then
  echo "WildFly уже запущен"
else
  cp "$RUN/dragon-service.war" "$RUN/wildfly/standalone/deployments/"
  CORS_ALLOWED_ORIGINS="https://se.ifmo.ru" \
  JAVA_OPTS="-Xms64m -Xmx384m -XX:MetaspaceSize=96M -XX:MaxMetaspaceSize=256m -Djava.net.preferIPv4Stack=true -Djboss.as.management.blocking.timeout=600 -Djboss.http.port=24180 -Djboss.https.port=24181 -Djboss.management.http.port=24182 -Djboss.management.https.port=24183" \
  nohup "$RUN/wildfly/bin/standalone.sh" > "$RUN/logs/wildfly.log" 2>&1 &
  echo "WildFly запускается (лог: logs/wildfly.log)"
fi

if pgrep -u "$UID_NOW" -f "$RUN/payara-micro.jar" >/dev/null 2>&1; then
  echo "Payara уже запущена"
else
  HZ_OPTS="--nohazelcast --startport 24188"
  echo "Payara: опции Hazelcast: $HZ_OPTS"
  SERVICE1_URL="https://localhost:24181/dragon-service" \
  SERVICE1_TRUSTSTORE_PATH="$RUN/truststore.p12" \
  SERVICE1_TRUSTSTORE_PASSWORD="changeit" \
  SERVICE1_READ_TIMEOUT_MS="12000" \
  CORS_ALLOWED_ORIGINS="https://se.ifmo.ru" \
  nohup java -Xmx256m -XX:MaxMetaspaceSize=192m -Djava.net.preferIPv4Stack=true \
    -Djavax.net.ssl.keyStore="$RUN/server.p12" -Djavax.net.ssl.keyStorePassword=changeit \
    -jar "$RUN/payara-micro.jar" --nocluster $HZ_OPTS --port 24186 --sslport 24187 --sslcert soa \
    --deploy "$RUN/killer-service.war" > "$RUN/logs/payara.log" 2>&1 &
  echo "Payara Micro запускается (лог: logs/payara.log)"
fi
echo "Проверка готовности: sh status.sh"
