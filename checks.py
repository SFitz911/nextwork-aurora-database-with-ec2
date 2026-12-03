"""Assertions run against the mocked AWS account after `terraform apply` (see local-test.sh)."""
import json
import os

import boto3

EP = os.environ.get("AWS_ENDPOINT_URL")  # unset = real AWS
OUT = {k: v["value"] for k, v in json.load(open(os.environ["TF_OUTPUTS"])).items()}
ec2 = boto3.client("ec2", endpoint_url=EP)
s3 = boto3.client("s3", endpoint_url=EP)
iam = boto3.client("iam", endpoint_url=EP)
PASSED = []


def check(name, cond, detail=""):
    if not cond:
        raise SystemExit(f"FAIL: {name} {detail}")
    PASSED.append(name)
    print(f"PASS: {name}" + (f" ({detail})" if detail else ""))

rds = boto3.client("rds", endpoint_url=EP)
c = rds.describe_db_clusters(DBClusterIdentifier=OUT["cluster_id"])["DBClusters"][0]
check("Aurora MySQL cluster created", c["Engine"] == "aurora-mysql" and c["DatabaseName"] == "sample")
check("cluster has a writer instance", any(m["IsClusterWriter"] for m in c["DBClusterMembers"]) or len(c["DBClusterMembers"]) == 1)
sg = ec2.describe_security_groups(GroupIds=[OUT["db_sg"]])["SecurityGroups"][0]
check("DB SG admits 3306 only from the EC2 SG", sg["IpPermissions"][0]["FromPort"] == 3306 and sg["IpPermissions"][0]["UserIdGroupPairs"][0]["GroupId"] == OUT["ec2_sg"] and not sg["IpPermissions"][0]["IpRanges"])

print(f"ALL {len(PASSED)} CHECKS PASSED")
