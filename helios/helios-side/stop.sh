#!/bin/sh
cd "$(dirname "$0")"
RUN="$(pwd)"
UID_NOW="$(id -u)"
pkill -u "$UID_NOW" -f "$RUN/wildfly" && echo "WildFly остановлен" || echo "WildFly не был запущен"
pkill -u "$UID_NOW" -f "$RUN/payara-micro.jar" && echo "Payara остановлена" || echo "Payara не была запущена"
