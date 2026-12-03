#!/usr/bin/env bash
# Real-AWS evidence: SSH into the EC2 client (EC2 Instance Connect, throwaway key), install the MySQL
# client and connect to the Aurora writer endpoint, like the guide. The password is never printed.
set -u
source "$(dirname "$0")/eic.sh"
EP=$(jq -r .writer_endpoint.value $TF_OUTPUTS)
I=$(aws ec2 describe-instances --filters Name=tag:Name,Values=nextwork-aurora-client Name=instance-state-name,Values=running --query 'Reservations[0].Instances[0].InstanceId' --output text)
echo "--- Aurora cluster"
aws rds describe-db-clusters --db-cluster-identifier nextwork-aurora --query 'DBClusters[0].[Engine,EngineVersion,Status,Endpoint]' --output text
aws rds describe-db-instances --db-instance-identifier nextwork-aurora-writer --query 'DBInstances[0].[DBInstanceClass,DBInstanceStatus,PubliclyAccessible]' --output text
wait_ssh $I || exit 1
eic_ssh $I "sudo dnf install -y -q mariadb105 >/dev/null 2>&1; mysql --version"
echo "--- from EC2: connect to $EP, create the table, insert + read rows"
{ echo "SELECT VERSION() AS aurora_mysql_version; SHOW DATABASES;"; cat sql/schema.sql; echo "INSERT INTO EMPLOYEES (NAME, ADDRESS) VALUES ('Ada Lovelace','London'),('Grace Hopper','Arlington'); SELECT * FROM EMPLOYEES;"; } > /tmp/aurora.sql
_push $I
{ printf '%s\n' "$TF_VAR_db_password"; cat /tmp/aurora.sql; } | ssh "${SSHO[@]}" ec2-user@$(_pubip $I) "read -r PW; MYSQL_PWD=\$PW mysql -h $EP -u admin --table sample"
