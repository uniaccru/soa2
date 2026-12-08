#!/bin/sh
cd "$(dirname "$0")"
RUN="$(pwd)"
code() { curl -s -o /dev/null -m 15 -w '%{http_code}' "$@"; }
echo "Процессы:"; pgrep -u "$(id -u)" -fl "$RUN/wildfly|$RUN/payara-micro.jar" | cut -c1-90
echo
echo "https сервис 1 (ждём 200):  $(code --cacert "$RUN/server.crt" 'https://localhost:24181/dragon-service/dragons?size=1')"
echo "https сервис 2 (ждём 404):  $(code --cacert "$RUN/server.crt" 'https://localhost:24187/killer-service/killer/dragon/find-by-cave-depth/-1')"
echo "http  сервис 1 (ждём 30x):  $(code 'http://localhost:24180/dragon-service/dragons')"
echo "http  сервис 2 (ждём 30x):  $(code 'http://localhost:24186/killer-service/killer/dragon/find-by-cave-depth/-1')"
echo
du -sh "$RUN"; zfs get "userquota@$USER,userused@$USER" /home/studs 2>/dev/null | tail -2
