#!/usr/bin/env bash
# Local stand-in for "connect to Aurora from EC2": a MySQL 8 container (Aurora MySQL 3 is MySQL 8 compatible)
# and a client container acting as the EC2 instance on the same private network.
set -euo pipefail
NET=nextwork-aurora-net; PW=local-only-$RANDOM
docker network create $NET >/dev/null 2>&1 || true
docker rm -f nw-aurora nw-ec2 >/dev/null 2>&1 || true
trap 'docker rm -f nw-aurora >/dev/null 2>&1; docker network rm $NET >/dev/null 2>&1 || true' EXIT
docker run -d --name nw-aurora --network $NET -e MYSQL_ROOT_PASSWORD=$PW -e MYSQL_DATABASE=sample -e MYSQL_USER=admin -e MYSQL_PASSWORD=$PW mysql:8.0 >/dev/null
for i in $(seq 60); do docker exec nw-aurora mysqladmin ping -uroot -p$PW --silent >/dev/null 2>&1 && break; sleep 2; done
sleep 3
run() { docker run --rm --network $NET -i mysql:8.0 mysql -h nw-aurora -P 3306 -u admin -p$PW sample "$@" 2>/dev/null; }
echo "From the 'EC2' client container:"
run -e "SELECT VERSION() AS mysql_version; SHOW DATABASES;"
run < sql/schema.sql
run -e "INSERT INTO EMPLOYEES (NAME, ADDRESS) VALUES ('Ada Lovelace','London'),('Grace Hopper','Arlington');"
n=$(run -N -e "SELECT COUNT(*) FROM EMPLOYEES;")
run -e "SELECT * FROM EMPLOYEES;"
[ "$n" = "2" ] && echo "PASS: connected over the network, created table, inserted + read 2 rows"
