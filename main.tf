# Aurora MySQL cluster + EC2 client in the default VPC (the guide's console setup, as code)
variable "ami_id" {
  type    = string
  default = "ami-12c6146b"
}
variable "db_password" {
  description = "Master password. Pass with -var or TF_VAR_db_password; never commit it."
  type        = string
  sensitive   = true
  default     = "change-me-locally-only"
}

data "aws_vpc" "default" { default = true }

resource "aws_security_group" "ec2" {
  name        = "nextwork-aurora-ec2"
  description = "EC2 client for Aurora"
  vpc_id      = data.aws_vpc.default.id
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "db" {
  name        = "nextwork-aurora-db"
  description = "MySQL only from the EC2 client SG"
  vpc_id      = data.aws_vpc.default.id
  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.ec2.id]
  }
}

resource "aws_rds_cluster" "aurora" {
  cluster_identifier     = "nextwork-aurora"
  engine                 = "aurora-mysql"
  database_name          = "sample"
  master_username        = "admin"
  master_password        = var.db_password
  vpc_security_group_ids = [aws_security_group.db.id]
  skip_final_snapshot    = true
}

resource "aws_rds_cluster_instance" "writer" {
  identifier         = "nextwork-aurora-writer"
  cluster_identifier = aws_rds_cluster.aurora.id
  instance_class     = "db.t3.medium"
  engine             = aws_rds_cluster.aurora.engine
}

resource "aws_instance" "client" {
  ami                    = var.ami_id
  instance_type          = "t2.micro"
  vpc_security_group_ids = [aws_security_group.ec2.id]
  tags                   = { Name = "nextwork-aurora-client" }
}

output "writer_endpoint" { value = aws_rds_cluster.aurora.endpoint }
output "cluster_id" { value = aws_rds_cluster.aurora.id }
output "db_sg" { value = aws_security_group.db.id }
output "ec2_sg" { value = aws_security_group.ec2.id }
