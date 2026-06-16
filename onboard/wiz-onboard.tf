terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }

    wiz = {
      source  = "AxtonGrams/wiz"
      version = ">= 1.0.0"
    }
  }
}

############################
# Providers
############################
provider "aws" {
  region = var.aws_region
}

provider "wiz" {
  wiz_url                = var.wiz_url
  wiz_auth_client_id     = var.wiz_auth_client_id
  wiz_auth_client_secret = var.wiz_auth_client_secret
  wiz_auth_audience      = "wiz-api"
}

############################
# Variables
############################
variable "aws_region" {
  type        = string
  description = "AWS region"
}

variable "wiz_url" {
  type        = string
  description = "Wiz API URL"
  sensitive   = true
}

variable "wiz_auth_client_id" {
  type        = string
  description = "Wiz service account client ID"
  sensitive   = true
}

variable "wiz_auth_client_secret" {
  type        = string
  description = "Wiz service account client secret"
  sensitive   = true
}

variable "wiz_aws_account_id" {
  type        = string
  description = "Wiz AWS Account ID (principal that assumes the role)"
  sensitive   = true
}

variable "wiz_external_id" {
  type        = string
  description = "External ID / nonce used in the trust policy"
  sensitive   = true
}

############################
# Naming
############################
variable "name_suffix" {
  type        = string
  description = "Suffix for resource names (e.g. -test)"
}

locals {
  wiz_role_name      = "WizAccess-Role${var.name_suffix}"
  wiz_policy_name    = "WizReadOnly-Policy${var.name_suffix}"
  wiz_connector_name = "wiz-aws-connector${var.name_suffix}"
}

############################
# AWS-side: IAM Role for Wiz
############################
data "aws_iam_policy_document" "wiz_trust_policy" {
  statement {
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${var.wiz_aws_account_id}:root"]
    }

    actions = ["sts:AssumeRole"]

    condition {
      test     = "StringEquals"
      variable = "sts:ExternalId"
      values   = [var.wiz_external_id]
    }
  }
}

resource "aws_iam_role" "wiz_access_role" {
  name               = local.wiz_role_name
  assume_role_policy = data.aws_iam_policy_document.wiz_trust_policy.json
}

############################
# Read-only permissions
############################
data "aws_iam_policy_document" "wiz_readonly_policy" {
  statement {
    effect = "Allow"
    actions = [
      "account:Get*",
      "acm:List*",
      "acm-pca:List*",
      "access-analyzer:List*",
      "accessanalyzer:List*",
      "airflow:List*",
      "amplify:List*",
      "apigateway:GET",
      "apprunner:List*",
      "appconfig:List*",
      "appfabric:List*",
      "appflow:List*",
      "application-autoscaling:Describe*",
      "applicationinsights:List*",
      "appstream:Describe*",
      "aps:List*",
      "athena:List*",
      "auditmanager:Get*",
      "auditmanager:List*",
      "autoscaling:Describe*",
      "backup:Describe*",
      "backup:List*",
      "backup-gateway:List*",
      "batch:Describe*",
      "bedrock:Get*",
      "bedrock:List*",
      "cassandra:Select",
      "cloudformation:Describe*",
      "cloudformation:List*",
      "cloudfront:List*",
      "cloudhsm:Describe*",
      "cloudsearch:Describe*",
      "cloudtrail:Describe*",
      "cloudtrail:List*",
      "cloudwatch:Describe*",
      "cloudwatch:Get*",
      "codeartifact:List*",
      "codebuild:List*",
      "codeconnections:List*",
      "codedeploy:List*",
      "codepipeline:List*",
      "cognito-idp:List*",
      "cognito-identity:List*",
      "comprehend:List*",
      "config:Describe*",
      "config:Get*",
      "databrew:List*",
      "datazone:List*",
      "datasync:List*",
      "dax:Describe*",
      "devops-guru:Describe*",
      "directconnect:Describe*",
      "dlm:Get*",
      "docdb-elastic:List*",
      "ds:Describe*",
      "dynamodb:List*",
      "ec2:Describe*",
      "ec2:Get*",
      "ec2:CreateSnapshot",
      "ec2:CreateTags",
      "ec2:ModifySnapshotAttribute",
      "ecr:Describe*",
      "ecr:Get*",
      "ecr-public:Describe*",
      "ecs:Describe*",
      "ecs:List*",
      "eks:Describe*",
      "eks:List*",
      "elasticache:Describe*",
      "elasticfilesystem:Describe*",
      "elasticloadbalancing:Describe*",
      "elasticmapreduce:Describe*",
      "elasticmapreduce:Get*",
      "emr-serverless:List*",
      "entityresolution:List*",
      "es:List*",
      "events:List*",
      "firehose:List*",
      "fis:List*",
      "frauddetector:Get*",
      "fsx:Describe*",
      "gamelift:Describe*",
      "gamelift:List*",
      "glacier:Get*",
      "glacier:List*",
      "glue:Get*",
      "glue:List*",
      "guardduty:List*",
      "healthlake:List*",
      "iam:Get*",
      "iam:List*",
      "iam:Generate*",
      "inspector2:Get*",
      "inspector2:BatchGet*",
      "internetmonitor:List*",
      "iotsitewise:List*",
      "iottwinmaker:List*",
      "kendra:List*",
      "kinesis:List*",
      "kinesisanalytics:List*",
      "kinesisvideo:List*",
      "kms:Describe*",
      "kms:List*",
      "lambda:List*",
      "lex:List*",
      "lightsail:Get*",
      "lookoutequipment:List*",
      "logs:Describe*",
      "logs:List*",
      "macie2:Get*",
      "m2:List*",
      "mediaconnect:List*",
      "mediaconvert:List*",
      "mediastore:List*",
      "medical-imaging:List*",
      "memorydb:Describe*",
      "mq:List*",
      "neptune-graph:List*",
      "network-firewall:List*",
      "networkmonitor:List*",
      "organizations:Describe*",
      "organizations:List*",
      "pcs:List*",
      "pipes:List*",
      "qbusiness:List*",
      "quicksight:Describe*",
      "ram:Get*",
      "rbin:List*",
      "rds:Describe*",
      "rds:List*",
      "redshift:Describe*",
      "redshift-serverless:List*",
      "rekognition:List*",
      "resiliencehub:List*",
      "resource-groups:Get*",
      "resource-groups:List*",
      "route53:List*",
      "route53resolver:List*",
      "s3:Get*",
      "s3:List*",
      "s3:PutInventoryConfiguration",
      "s3express:List*",
      "sagemaker:List*",
      "scheduler:List*",
      "secretsmanager:List*",
      "securityhub:Describe*",
      "serverlessrepo:List*",
      "servicediscovery:List*",
      "ses:Get*",
      "ses:List*",
      "shield:Describe*",
      "shield:List*",
      "snowball:List*",
      "sns:List*",
      "sqs:List*",
      "ssm:Describe*",
      "ssm:Get*",
      "ssm:List*",
      "states:List*",
      "swf:List*",
      "tag:Get*",
      "textract:List*",
      "timestream:Describe*",
      "timestream:List*",
      "transfer:List*",
      "transcribe:List*",
      "translate:List*",
      "wellarchitected:List*",
      "workmail:List*",
      "workspaces:Describe*",
      "xray:Get*",
      "lambda:Get*",
      "secretsmanager:Get*",
      "secretsmanager:Describe*",
      "dynamodb:Describe*",
      "ses:Describe*",
      "kms:Get*",
      "events:Describe*",
      "mediaconvert:Get*",
      "athena:Get*",
      "cloudformation:Get*",
      "appstream:List*",
      "dms:Describe*",
      "aoss:List*",
      "appsync:List*",
      "cleanrooms:List*",
      "codestar-notifications:List*",
      "wafv2:List*",
      "frauddetector:GetDetectors",
      "dynamodb:Get*",
      "appstream:List*",
      "elasticmapreduce:List*",
      "bedrock-agentcore:List*",
      "macie2:List*",
      "appstream:ListTagsForResource",
      "dynamodb:DescribeTable",
      "dynamodb:Scan",
      "kms:Decrypt",
      "kms:CreateGrant",
      "ec2:DeleteSnapshot"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "wiz_readonly" {
  name   = local.wiz_policy_name
  policy = data.aws_iam_policy_document.wiz_readonly_policy.json
}

resource "aws_iam_role_policy_attachment" "wiz_attach" {
  role       = aws_iam_role.wiz_access_role.name
  policy_arn = aws_iam_policy.wiz_readonly.arn
}

############################
# Wiz-side: AWS Connector
############################
resource "wiz_connector_aws" "aws_connector" {
  name = local.wiz_connector_name

  auth_params = jsonencode({
    customerRoleARN = aws_iam_role.wiz_access_role.arn
  })

  extra_config = jsonencode({
    skipOrganizationScan   = true
    optedInRegions         = [var.aws_region]
    excludedAccounts       = []
    excludedOUs            = []
    auditLogMonitorEnabled = false
  })
}

############################
# Outputs
############################
output "wiz_role_arn" {
  value = aws_iam_role.wiz_access_role.arn
}

output "wiz_connector_id" {
  value = wiz_connector_aws.aws_connector.id
}