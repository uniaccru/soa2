#!/bin/sh
set -eu
umask 077
cd "$(dirname "$0")"
RUN="$(pwd)"
. "$RUN/env.sh"
if [ "$DB_NAME" = CHANGE_ME ] || [ "$DB_PASSWORD" = CHANGE_ME ]; then
  echo "Заполни env.sh (DB_NAME, DB_PASSWORD)"; exit 1
fi

WILDFLY_VERSION=34.0.1.Final
PAYARA_VERSION=6.2025.1
PG_VERSION=42.7.4
unset _JAVA_OPTIONS || true
export JAVA_TOOL_OPTIONS="-Xms32m -Xmx256m -XX:MaxMetaspaceSize=192m -XX:CompressedClassSpaceSize=128m -XX:ReservedCodeCacheSize=64m" 
mkdir -p "$RUN/logs"

echo "Квота до установки:"; zfs get "userquota@$USER,userused@$USER" /home/studs || true

if [ ! -x "$RUN/wildfly/bin/standalone.sh" ]; then
  echo "== Скачиваю WildFly $WILDFLY_VERSION (архив не сохраняется, чтобы не тратить квоту)"
  curl -fSL "https://github.com/wildfly/wildfly/releases/download/$WILDFLY_VERSION/wildfly-$WILDFLY_VERSION.tar.gz" \
    | tar -xzf - -C "$RUN"
  mv "$RUN/wildfly-$WILDFLY_VERSION" "$RUN/wildfly"
fi

if [ ! -f "$RUN/payara-micro.jar" ]; then
  echo "== Скачиваю Payara Micro $PAYARA_VERSION"
  curl -fSL -o "$RUN/payara-micro.jar" \
    "https://repo1.maven.org/maven2/fish/payara/extras/payara-micro/$PAYARA_VERSION/payara-micro-$PAYARA_VERSION.jar"
fi

if [ ! -f "$RUN/.wildfly-configured" ]; then
  echo "== Настраиваю WildFly: драйвер и datasource БД, HTTPS, порты"
  curl -fSL -o "$RUN/postgresql.jar" \
    "https://repo1.maven.org/maven2/org/postgresql/postgresql/$PG_VERSION/postgresql-$PG_VERSION.jar"
  cp "$RUN/server.p12" "$RUN/wildfly/standalone/configuration/server.p12"
  cat > "$RUN/configure.cli" <<CLI
embed-server --server-config=standalone.xml --std-out=echo
module add --name=org.postgresql --resources=$RUN/postgresql.jar --dependencies=javax.api,jakarta.transaction.api
/subsystem=datasources/jdbc-driver=postgresql:add(driver-name=postgresql,driver-module-name=org.postgresql,driver-class-name=org.postgresql.Driver)
data-source add --name=DragonDS --jndi-name=java:/jdbc/DragonDS --driver-name=postgresql --connection-url=jdbc:postgresql://$DB_HOST:$DB_PORT/$DB_NAME --user-name=$DB_USER --password=$DB_PASSWORD --min-pool-size=1 --max-pool-size=5 --check-valid-connection-sql="SELECT 1" --validate-on-match=true
/subsystem=elytron/key-store=soaKS:add(path=server.p12, relative-to=jboss.server.config.dir, type=PKCS12, credential-reference={clear-text=changeit})
/subsystem=elytron/key-manager=soaKM:add(key-store=soaKS, credential-reference={clear-text=changeit})
/subsystem=elytron/server-ssl-context=soaSSC:add(key-manager=soaKM)
/subsystem=undertow/server=default-server/https-listener=https:write-attribute(name=ssl-context, value=soaSSC)
/socket-binding-group=standard-sockets/socket-binding=txn-recovery-environment:write-attribute(name=port,value=24184)
/socket-binding-group=standard-sockets/socket-binding=txn-status-manager:write-attribute(name=port,value=24185)
stop-embedded-server
CLI
  "$RUN/wildfly/bin/jboss-cli.sh" --file="$RUN/configure.cli"
  rm -f "$RUN/configure.cli" "$RUN/postgresql.jar" 
  touch "$RUN/.wildfly-configured"
fi

echo "== Готово. Занято места:"; du -sh "$RUN"
zfs get "userquota@$USER,userused@$USER" /home/studs || true
echo "Дальше: sh start.sh"
