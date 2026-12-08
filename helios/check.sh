#!/usr/bin/env bash
set -uo pipefail
LOGIN="${1:?Использование: $0 <логин на helios>}"
cd "$(dirname "$0")/.."
GW="https://se.ifmo.ru/~$LOGIN/soa2/api.php"

echo "Жду сервис 1: $GW/dragon-service/dragons"
until [[ "$(curl -s -o /dev/null -w '%{http_code}' -m 25 "$GW/dragon-service/dragons?size=1")" == "200" ]]; do
  echo "  ещё не готов ($(date +%H:%M:%S))"; sleep 20
done
echo "Жду сервис 2..."
until [[ "$(curl -s -o /dev/null -w '%{http_code}' -m 25 "$GW/killer-service/killer/dragon/find-by-cave-depth/-1")" == "404" ]]; do
  echo "  ещё не готов ($(date +%H:%M:%S))"; sleep 20
done

BASE="$GW/killer-service" S1="$GW/dragon-service" ./killer-service/scripts/check-stage4.sh
