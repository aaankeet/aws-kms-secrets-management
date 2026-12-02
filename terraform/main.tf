# Get current account
data "aws_caller_identity" "current" {}

# Get the existing key
data "aws_kms_key" "ssm" {
  key_id = "alias/aws/ssm"
}

locals {
  parameter_arn = "arn:aws:ssm:ap-south-1:${data.aws_caller_identity.current.account_id}:parameter/lab/app/db-password"
  account_root = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
}

# Generate IAM Policy document
data "aws_iam_policy_document" "assume_role" {
  statement {
    effect = "Allow"

    principals {
      type = "AWS"
      identifiers = [local.account_root]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "secret_reader" {
  name = "lab-secret-reader"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "reader" {
  statement {
    sid = "ReadOnlyTheLabSecret"
    effect = "Allow"
    actions = ["ssm:GetParameter"]
    resources = [local.parameter_arn]
  }
  statement {
    sid = "DecryptOnlyThroughSSMForThisParameter"
    effect = "Allow"
    actions   = ["kms:Decrypt"]
    resources = [data.aws_kms_key.ssm.arn]

  condition {
    test     = "StringEquals"
    variable = "kms:ViaService"
    values   = ["ssm.ap-south-1.amazonaws.com"]
  }
  condition {
    test     = "StringEquals"
    variable = "kms:EncryptionContext:PARAMETER_ARN"
    values   = [local.parameter_arn]
  }
  }
  statement {
    sid    = "DenyParameterHistory"
    effect = "Deny"
    actions = [
       "ssm:GetParameterHistory"
    ]
    resources = [local.parameter_arn]
  }
}
