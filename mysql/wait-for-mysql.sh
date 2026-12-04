DOT='\033[0;37m.\033[0m'
MYSQL_CONTAINER=$(docker compose ps -q mysql)
while [[ "$(docker inspect --format "{{json .State.Health.Status }}" "$MYSQL_CONTAINER")" != "\"healthy\"" ]]; do printf ${DOT}; sleep 5; done
echo ""
