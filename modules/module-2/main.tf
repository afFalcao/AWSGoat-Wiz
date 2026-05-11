terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 3.27"
    }
  }
}

provider "aws" {
  region = "eu-west-1"
}

data "aws_caller_identity" "current" {}

data "aws_availability_zones" "available" {
  state = "available"
}

# VPC Config for public access
resource "aws_vpc" "lab-vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = {
    Name = "AWS_GOAT_VPC"
  }
}
resource "aws_subnet" "lab-subnet-public-1" {
  vpc_id                  = aws_vpc.lab-vpc.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true
  availability_zone       = data.aws_availability_zones.available.names[0]
}
resource "aws_internet_gateway" "my_vpc_igw" {
  vpc_id = aws_vpc.lab-vpc.id
  tags = {
    Name = "My VPC - Internet Gateway"
  }
}
resource "aws_route_table" "my_vpc_us_east_1_public_rt" {
  vpc_id = aws_vpc.lab-vpc.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.my_vpc_igw.id
  }

  tags = {
    Name = "Public Subnet Route Table."
  }
}

resource "aws_route_table_association" "my_vpc_us_east_1a_public" {
  subnet_id      = aws_subnet.lab-subnet-public-1.id
  route_table_id = aws_route_table.my_vpc_us_east_1_public_rt.id
}
resource "aws_subnet" "lab-subnet-public-1b" {
  vpc_id                  = aws_vpc.lab-vpc.id
  cidr_block              = "10.0.128.0/24"
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = true
}
resource "aws_route_table_association" "my_vpc_us_east_1b_public" {
  subnet_id      = aws_subnet.lab-subnet-public-1b.id
  route_table_id = aws_route_table.my_vpc_us_east_1_public_rt.id
}

resource "aws_security_group" "ecs_sg" {
  name        = "ECS-SG"
  description = "SG for cluster created from terraform"
  vpc_id      = aws_vpc.lab-vpc.id

  ingress {
    from_port       = 0
    to_port         = 65535
    protocol        = "tcp"
    security_groups = [aws_security_group.load_balancer_security_group.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Create Database Subnet Group
# terraform aws db subnet group
resource "aws_db_subnet_group" "database-subnet-group" {
  name        = "database subnets"
  subnet_ids  = [aws_subnet.lab-subnet-public-1.id, aws_subnet.lab-subnet-public-1b.id]
  description = "Subnets for Database Instance"

  tags = {
    Name = "Database Subnets"
  }
}

# Create Security Group for the Database
# terraform aws create security group

resource "aws_security_group" "database-security-group" {
  name        = "Database Security Group"
  description = "Enable MYSQL Aurora access on Port 3306"
  vpc_id      = aws_vpc.lab-vpc.id

  ingress {
    description     = "MYSQL/Aurora Access"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = ["${aws_security_group.ecs_sg.id}"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "rds-db-sg"
  }

}

# Create Database Instance Restored from DB Snapshots
# terraform aws db instance
resource "aws_db_instance" "database-instance" {
  identifier             = "aws-goat-db"
  allocated_storage      = 10
  instance_class         = "db.t3.micro"
  engine                 = "mysql"
  engine_version         = "8.0"
  username               = "root"
  password               = "T2kVB3zgeN3YbrKS"
  parameter_group_name   = "default.mysql8.0"
  skip_final_snapshot    = true
  availability_zone      = "eu-west-1a"
  db_subnet_group_name   = aws_db_subnet_group.database-subnet-group.name
  vpc_security_group_ids = [aws_security_group.database-security-group.id]
}



resource "aws_security_group" "load_balancer_security_group" {
  name        = "Load-Balancer-SG"
  description = "SG for load balancer created from terraform"
  vpc_id      = aws_vpc.lab-vpc.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = {
    Name = "aws-goat-m2-sg"
  }
}



resource "aws_iam_role" "ecs-instance-role" {
  name                 = "ecs-instance-role"
  path                 = "/"
  permissions_boundary = aws_iam_policy.instance_boundary_policy.arn
  assume_role_policy = jsonencode({
    "Version" : "2008-10-17",
    "Statement" : [
      {
        "Sid" : "",
        "Effect" : "Allow",
        "Principal" : {
          "Service" : "ec2.amazonaws.com"
        },
        "Action" : "sts:AssumeRole"
      }
    ]
  })
}


resource "aws_iam_role_policy_attachment" "ecs-instance-role-attachment-1" {
  role       = aws_iam_role.ecs-instance-role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEC2ContainerServiceforEC2Role"
}
resource "aws_iam_role_policy_attachment" "ecs-instance-role-attachment-2" {
  role       = aws_iam_role.ecs-instance-role.name
  policy_arn = "arn:aws:iam::aws:policy/IAMFullAccess"
}

resource "aws_iam_role_policy_attachment" "ecs-instance-role-attachment-3" {
  role       = aws_iam_role.ecs-instance-role.name
  policy_arn = aws_iam_policy.ecs_instance_policy.arn
}

resource "aws_iam_policy" "ecs_instance_policy" {
  name = "aws-goat-instance-policy"
  policy = jsonencode({
    "Statement" : [
      {
        "Action" : [
          "ssm:*",
          "ssmmessages:*",
          "ec2:RunInstances",
          "ec2:Describe*"
        ],
        "Effect" : "Allow",
        "Resource" : "*",
        "Sid" : "Pol1"
      }
    ],
    "Version" : "2012-10-17"
  })
}

resource "aws_iam_policy" "instance_boundary_policy" {
  name = "aws-goat-instance-boundary-policy"
  policy = jsonencode({
    "Statement" : [
      {
        "Action" : [
          "iam:List*",
          "iam:Get*",
          "iam:PassRole",
          "iam:PutRole*",
          "ssm:*",
          "ssmmessages:*",
          "ec2:RunInstances",
          "ec2:Describe*",
          "ecs:*",
          "ecr:*",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ],
        "Effect" : "Allow",
        "Resource" : "*",
        "Sid" : "Pol1"
      }
    ],
    "Version" : "2012-10-17"
  })
}

resource "aws_iam_instance_profile" "ec2-deployer-profile" {
  name = "ec2Deployer"
  path = "/"
  role = aws_iam_role.ec2-deployer-role.id
}
resource "aws_iam_role" "ec2-deployer-role" {
  name = "ec2Deployer-role"
  path = "/"
  assume_role_policy = jsonencode({
    "Version" : "2008-10-17",
    "Statement" : [
      {
        "Sid" : "",
        "Effect" : "Allow",
        "Principal" : {
          "Service" : "ec2.amazonaws.com"
        },
        "Action" : "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_policy" "ec2_deployer_admin_policy" {
  name = "ec2DeployerAdmin-policy"
  policy = jsonencode({
    "Statement" : [
      {
        "Action" : [
          "*"
        ],
        "Effect" : "Allow",
        "Resource" : "*",
        "Sid" : "Policy1"
      }
    ],
    "Version" : "2012-10-17"
  })
}

resource "aws_iam_role_policy_attachment" "ec2-deployer-role-attachment" {
  role       = aws_iam_role.ec2-deployer-role.name
  policy_arn = aws_iam_policy.ec2_deployer_admin_policy.arn
}

resource "aws_iam_instance_profile" "ecs-instance-profile" {
  name = "ecs-instance-profile"
  path = "/"
  role = aws_iam_role.ecs-instance-role.id
}
resource "aws_iam_role" "ecs-task-role" {
  name = "ecs-task-role"
  path = "/"
  assume_role_policy = jsonencode({
    "Version" : "2012-10-17",
    "Statement" : [
      {
        "Sid" : "",
        "Effect" : "Allow",
        "Principal" : {
          "Service" : "ecs-tasks.amazonaws.com"
        },
        "Action" : "sts:AssumeRole"
      }
    ]
    }
  )
}

resource "aws_iam_role_policy_attachment" "ecs-task-role-attachment" {
  role       = aws_iam_role.ecs-task-role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}
resource "aws_iam_role_policy_attachment" "ecs-task-role-attachment-2" {
  role       = aws_iam_role.ecs-task-role.name
  policy_arn = "arn:aws:iam::aws:policy/SecretsManagerReadWrite"
}

resource "aws_iam_role_policy_attachment" "ecs-instance-role-attachment-ssm" {
  role       = aws_iam_role.ecs-instance-role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}


data "aws_ami" "ecs_optimized_ami" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-ecs-hvm-2.0.202*-x86_64-ebs"]
  }
}

# Ubuntu 20.04 AMI for vulnerable demo (18.04 is EOL)
data "aws_ami" "ubuntu_18_04" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-focal-20.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}


resource "aws_launch_template" "ecs_launch_template" {
  name_prefix   = "ecs-launch-template-"
  image_id      = data.aws_ami.ecs_optimized_ami.id
  instance_type = "t2.micro"

  iam_instance_profile {
    name = aws_iam_instance_profile.ecs-instance-profile.name
  }

  vpc_security_group_ids = [aws_security_group.ecs_sg.id]
  user_data              = base64encode(data.template_file.user_data.rendered)
}

resource "aws_autoscaling_group" "ecs_asg" {
  name                = "ECS-lab-asg"
  vpc_zone_identifier = [aws_subnet.lab-subnet-public-1.id]
  desired_capacity    = 1
  min_size            = 0
  max_size            = 1

  launch_template {
    id      = aws_launch_template.ecs_launch_template.id
    version = "$Latest"
  }
}


resource "aws_ecs_cluster" "cluster" {
  name = "ecs-lab-cluster"

  tags = {
    name = "ecs-cluster-name"
  }
}

data "template_file" "user_data" {
  template = file("${path.module}/resources/ecs/user_data.tpl")
}

resource "aws_ecs_task_definition" "task_definition" {
  container_definitions    = data.template_file.task_definition_json.rendered
  family                   = "ECS-Lab-Task-definition"
  network_mode             = "bridge"
  memory                   = "512"
  cpu                      = "512"
  requires_compatibilities = ["EC2"]
  task_role_arn            = aws_iam_role.ecs-task-role.arn

  pid_mode = "host"
  volume {
    name      = "modules"
    host_path = "/lib/modules"
  }
  volume {
    name      = "kernels"
    host_path = "/usr/src/kernels"
  }
}

data "template_file" "task_definition_json" {
  template = templatefile("${path.module}/resources/ecs/task_definition.json", {
    RDS_ENDPOINT = trimsuffix(aws_db_instance.database-instance.endpoint, ":3306")
  })
}



resource "aws_ecs_service" "worker" {
  name                              = "ecs_service_worker"
  cluster                           = aws_ecs_cluster.cluster.id
  task_definition                   = aws_ecs_task_definition.task_definition.arn
  desired_count                     = 1
  health_check_grace_period_seconds = 2147483647

  load_balancer {
    target_group_arn = aws_lb_target_group.target_group.arn
    container_name   = "aws-goat-m2"
    container_port   = 80
  }
  depends_on = [aws_lb_listener.listener]
}

resource "aws_alb" "application_load_balancer" {
  name               = "aws-goat-m2-alb"
  internal           = false
  load_balancer_type = "application"
  subnets            = [aws_subnet.lab-subnet-public-1.id, aws_subnet.lab-subnet-public-1b.id]
  security_groups    = [aws_security_group.load_balancer_security_group.id]

  tags = {
    Name = "aws-goat-m2-alb"
  }
}

resource "aws_lb_target_group" "target_group" {
  name        = "aws-goat-m2-tg"
  port        = 80
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = aws_vpc.lab-vpc.id

  tags = {
    Name = "aws-goat-m2-tg"
  }
}

resource "aws_lb_listener" "listener" {
  load_balancer_arn = aws_alb.application_load_balancer.id
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.target_group.id
  }
}


resource "aws_secretsmanager_secret" "rds_creds" {
  name                    = "RDS_CREDS"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "secret_version" {
  secret_id     = aws_secretsmanager_secret.rds_creds.id
  secret_string = <<EOF
   {
    "username": "root",
    "password": "T2kVB3zgeN3YbrKS"
   }
EOF
}

resource "null_resource" "cleanup" {
  provisioner "local-exec" {
    command     = "echo 'Cleanup completed'"
    interpreter = ["/bin/bash", "-c"]
  }

  depends_on = [
    aws_ecs_task_definition.task_definition
  ]
}


/* Creating a S3 Bucket for Terraform state file upload. */
resource "aws_s3_bucket" "bucket_tf_files_2" {
  bucket        = "do-not-delete-awsgoat-state-files-2-${data.aws_caller_identity.current.account_id}"
  force_destroy = true
  tags = {
    Name        = "Do not delete Bucket"
    Environment = "Dev"
  }
}

/* --- Insecure resources added intentionally to reproduce Wiz findings --- */

resource "aws_security_group" "internal_service_sg" {
  name        = "internal-service-sg"
  description = "Service meant to be internal only (misconfigured to be internet-exposed)"
  vpc_id      = aws_vpc.lab-vpc.id

  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "internal-service-sg"
    Purpose = "internal-only (misconfigured)"
  }
}

resource "aws_instance" "internal_service" {
  ami                    = data.aws_ami.ecs_optimized_ami.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.lab-subnet-public-1.id
  vpc_security_group_ids = [aws_security_group.internal_service_sg.id]

  tags = {
    Name        = "internal-service"
    InternalOnly = "true"
  }

  user_data = <<EOF
#!/bin/bash
yum install -y python3
nohup python3 -m http.server 8080 --directory /var/www/html &>/dev/null &
EOF
}

/* UVM: EC2 with low-severity vulnerabilities (Apache 2.4.49 RCE, etc), left private initially, then exposed */
resource "aws_security_group" "vuln_app_sg" {
  name        = "vuln-app-sg"
  description = "SG for vulnerable app (initially private, then exposed)"
  vpc_id      = aws_vpc.lab-vpc.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "vuln-app-sg"
  }
}

/* Create IAM role for vulnerable EC2 with access to secrets (simulating credential exposure path) */
resource "aws_iam_role" "vuln_app_role" {
  name = "vuln-app-ec2-role"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Principal = {
          Service = "ec2.amazonaws.com"
        },
        Action = "sts:AssumeRole"
      }
    ]
  })
}

/* Allow the vulnerable EC2 to read the admin secrets from SecretsManager */
resource "aws_iam_role_policy" "vuln_app_secrets_policy" {
  name = "vuln-app-read-secrets"
  role = aws_iam_role.vuln_app_role.id
  
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ],
        Resource = aws_secretsmanager_secret.admin_credentials.arn
      }
    ]
  })
}

resource "aws_iam_instance_profile" "vuln_app_profile" {
  name = "vuln-app-instance-profile"
  role = aws_iam_role.vuln_app_role.name
}

/* Create a secret with admin credentials (attacker goal) */
resource "aws_secretsmanager_secret" "admin_credentials" {
  name                    = "admin-credentials-secret"
  recovery_window_in_days = 0
  
  tags = {
    Purpose = "Admin credentials UVM attack path demo"
  }
}

resource "aws_secretsmanager_secret_version" "admin_credentials_version" {
  secret_id = aws_secretsmanager_secret.admin_credentials.id
  secret_string = jsonencode({
    username = "admin"
    password = "SuperSecretAdminPassword123!"
    access_key_id = "AKIA1234567890EXAMPLE"
    secret_access_key = "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"
    description = "Admin credentials - Used in production systems"
  })
}

resource "aws_instance" "vuln_app" {
  ami                    = data.aws_ami.ubuntu_18_04.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.lab-subnet-public-1.id
  vpc_security_group_ids = [aws_security_group.vuln_app_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.vuln_app_profile.name

  tags = {
    Name           = "vuln-app-server"
    Vulnerabilities = "Multiple Low Severity CVEs: CVE-2018-18074, CVE-2019-11324, CVE-2017-18342, CVE-2019-10906 (Python 2.7 EOL + vulnerable libraries)"
  }

  user_data = <<EOF
#!/bin/bash
# Educational Vulnerable Demo: Low CVE → Critical due to internet exposure
# Install Python 2.7 (EOL) with vulnerable libraries

# Update system
apt-get update -y

# Install Python 2.7 and pip
apt-get install -y python2.7 python-pip

# Install vulnerable library versions
pip2 install requests==2.6.0      # CVE-2018-18074 (Low: 3.3)
pip2 install urllib3==1.24.1      # CVE-2019-11324 (Low: 3.7)
pip2 install PyYAML==3.12         # CVE-2017-18342 (Low: 3.7)
pip2 install Jinja2==2.10.0       # CVE-2019-10906 (Low: 3.7)

# Install Flask for the vulnerable web app
pip2 install flask==0.12.2

# Install Apache (for additional low CVE context)
apt-get install -y apache2

# Create sensitive data directory
mkdir -p /opt/sensitive-data
echo "customer_id,email,credit_card" > /opt/sensitive-data/customers.csv
echo "12345,user@example.com,4111-1111-1111-1111" >> /opt/sensitive-data/customers.csv
echo "67890,admin@company.com,5555-6666-7777-8888" >> /opt/sensitive-data/customers.csv

# Create vulnerable Flask application
mkdir -p /var/www/vulnerable-app
cat > /var/www/vulnerable-app/app.py << 'APP_EOF'
#!/usr/bin/env python2.7
# -*- coding: utf-8 -*-

import requests  # Versão vulnerável 2.6.0
import yaml      # PyYAML 3.12 vulnerável
from flask import Flask, request, render_template_string

app = Flask(__name__)

@app.route('/')
def index():
    template = '''
    <html>
    <head><title>Educational Vulnerable Application</title></head>
    <body>
        <h1>Educational Vulnerable Application</h1>
        <p><strong>This demonstrates: Low Severity CVE Becomes Critical</strong></p>
        
        
        <form action="/process" method="POST">
            <label>Enter URL to fetch (demonstrates vulnerable requests library):</label><br>
            <input type="text" name="url" placeholder="http://example.com" size="50">
            <button type="submit">Fetch URL</button>
        </form>
        
        <p><em>This app is intentionally vulnerable for educational purposes.</em></p>
    </body>
    </html>
    '''
    return render_template_string(template)

@app.route('/process', methods=['POST'])
def process():
    # Usa biblioteca vulnerável para fazer request
    url = request.form.get('url', '')
    try:
        # requests 2.6.0 tem CVE-2018-18074 (redirect vulnerability)
        response = requests.get(url, timeout=5)
        return f"<pre>Status: {response.status_code}\nContent-Length: {len(response.text)}</pre>"
    except Exception as e:
        return f"<pre>Error: {str(e)}</pre>"

if __name__ == '__main__':
    # Rodar em 0.0.0.0 para aceitar conexões externas
    app.run(host='0.0.0.0', port=8080, debug=True)

APP_EOF

# Create systemd service for the vulnerable app
cat > /etc/systemd/system/vulnerable-app.service << 'SERVICE_EOF'
[Unit]
Description=Educational Vulnerable Flask Application
After=network.target

[Service]
Type=simple
User=ubuntu
WorkingDirectory=/var/www/vulnerable-app
ExecStart=/usr/bin/python2.7 /var/www/vulnerable-app/app.py
Restart=always

[Install]
WantedBy=multi-user.target
SERVICE_EOF

# Set permissions
chown -R ubuntu:ubuntu /var/www/vulnerable-app
chown -R ubuntu:ubuntu /opt/sensitive-data

# Enable and start services
systemctl daemon-reload
systemctl enable vulnerable-app
systemctl start vulnerable-app
systemctl start apache2
systemctl enable apache2

# Create Apache index page
cat > /var/www/html/index.html << 'HTML_EOF'
<!DOCTYPE html>
<html>
<head><title>Educational Vulnerable Server</title></head>
<body>
    <h1>Educational Vulnerable Server</h1>
    <p>This server demonstrates how low-severity CVEs become critical due to internet exposure.</p>
    
    <h3>Access Points:</h3>
    <ul>
        <li><a href="/vulnerable-app/">Flask App (Port 8080)</a> - Vulnerable Python libraries</li>
        <li>SSH Access - Port 22 (0.0.0.0/0)</li>
    </ul>
    
    <h3>Installed Vulnerabilities:</h3>
    <ul>
        <li>Python 2.7 (EOL)</li>
        <li>requests 2.6.0 (CVE-2018-18074)</li>
        <li>urllib3 1.24.1 (CVE-2019-11324)</li>
        <li>PyYAML 3.12 (CVE-2017-18342)</li>
        <li>Jinja2 2.10.0 (CVE-2019-10906)</li>
    </ul>
    
    <div style="border: 2px solid red; padding: 10px; margin: 20px 0;">
        <strong>SECURITY WARNING:</strong> This server is intentionally vulnerable and exposed to the internet for educational purposes only.
    </div>
</body>
</html>
HTML_EOF

# Verify installations
python2.7 --version
pip2 list | grep -E "(requests|urllib3|PyYAML|Jinja2)"

EOF
}

/* Vulnerable ECS task + public exposure to simulate UVM escalation (publicly reachable container image with known vulnerabilities) */
resource "aws_lb_target_group" "vuln_tg" {
  name        = "aws-goat-vuln-tg"
  port        = 8081
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = aws_vpc.lab-vpc.id

  health_check {
    path     = "/"
    interval = 30
  }

  tags = {
    Name = "vuln-target-group"
  }
}

resource "aws_lb_listener" "vuln_listener" {
  load_balancer_arn = aws_alb.application_load_balancer.arn
  port              = 8081
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.vuln_tg.arn
  }
}

resource "aws_ecs_task_definition" "vuln_task" {
  family                   = "vuln-app-task"
  network_mode             = "bridge"
  requires_compatibilities = ["EC2"]
  task_role_arn            = aws_iam_role.ecs-task-role.arn

  container_definitions = jsonencode([
    {
      name  = "vuln-app"
      image = "vulnerables/web-dvwa:latest"
      essential = true
      memory = 256
      cpu = 256
      portMappings = [
        {
          containerPort = 80
          hostPort      = 8081
          protocol      = "tcp"
        }
      ]
    }
  ])
}

resource "aws_ecs_service" "vuln_service" {
  name            = "vuln_service"
  cluster         = aws_ecs_cluster.cluster.id
  task_definition = aws_ecs_task_definition.vuln_task.arn
  desired_count   = 1

  load_balancer {
    target_group_arn = aws_lb_target_group.vuln_tg.arn
    container_name   = "vuln-app"
    container_port   = 80
  }

  depends_on = [aws_lb_listener.vuln_listener]
}

/* CIEM: create a role with AdministratorAccess and a low-risk user that can pass that role + run EC2 (hidden escalation path) */
resource "aws_iam_role" "hidden_admin" {
  name = "hidden_admin_role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Principal = {
          Service = "ec2.amazonaws.com",
          AWS = aws_iam_user.escalation_user.arn
        },
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "hidden_admin_attach" {
  role       = aws_iam_role.hidden_admin.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

resource "aws_iam_instance_profile" "hidden_admin_profile" {
  name = "hidden_admin_profile"
  role = aws_iam_role.hidden_admin.name
}

/* CIEM escalation user: can run EC2 instances with admin role + read secrets + create access keys */
resource "aws_iam_user" "escalation_user" {
  name = "escalation_user"
  tags = {
    Purpose = "CIEM test user - low-risk permissions forming escalation chain"
  }
}

resource "aws_iam_user_policy" "escalation_user_policy" {
  name = "escalation_user_inline_policy"
  user = aws_iam_user.escalation_user.name
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = [
          "ec2:RunInstances",
          "ec2:CreateTags",
          "ec2:DescribeInstances",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeSubnets"
        ],
        Resource = "*"
      },
      {
        Effect = "Allow",
        Action = "iam:PassRole",
        Resource = aws_iam_role.hidden_admin.arn
      },
      {
        Effect = "Allow",
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ],
        Resource = "${aws_secretsmanager_secret.rds_creds.arn}"
      },
      {
        Effect = "Allow",
        Action = [
          "iam:CreateAccessKey",
          "iam:ListAccessKeys",
          "iam:GetUser"
        ],
        Resource = "arn:aws:iam::*:user/escalation_user"
      },
      {
        Effect = "Allow",
        Action = "iam:CreateAccessKey",
        Resource = aws_iam_user.admin_user.arn
      },
      {
        Effect = "Allow",
        Action = "sts:AssumeRole",
        Resource = aws_iam_role.hidden_admin.arn
      }
    ]
  })
}

/* CIEM: Admin IAM user for escalation demonstration */
resource "aws_iam_user" "admin_user" {
  name = "admin_user"
  tags = {
    Purpose = "Admin user for CIEM escalation demo"
  }
}

resource "aws_iam_user_policy_attachment" "admin_user_attach" {
  user       = aws_iam_user.admin_user.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

/* --- End inserted resources --- */

output "ad_Target_URL" {
  value = "${aws_alb.application_load_balancer.dns_name}:80/login.php"
}
