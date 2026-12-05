# Get current account
data "aws_caller_identity" "current" {}

# Get the existing AWS Managed Key
data "aws_kms_key" "ssm" {
  key_id = "alias/aws/ssm"
}

# Get the existing secret from secrets manager
data "aws_secretsmanager_secret" "database_credentials" {
  name = "lab/database/credentials"
}

locals {
  parameter_arn = "arn:aws:ssm:ap-south-1:${data.aws_caller_identity.current.account_id}:parameter/lab/app/db-password"
  account_root  = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
}

# Get IAM Policy document
data "aws_iam_policy_document" "assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = [local.account_root]
    }

    actions = ["sts:AssumeRole"]
  }
}

# Authorized Reader Role with Assume Role Policy Attached
resource "aws_iam_role" "secret_reader" {
  name                 = "lab-secret-reader"
  assume_role_policy   = data.aws_iam_policy_document.assume_role.json
  max_session_duration = 3600
}

/*
The Unauthorized reader role
It has no permissions to read the parameter or decrypt it.
*/
resource "aws_iam_role" "unauthorized_reader" {
  name                 = "lab-unauthorized-reader-role"
  assume_role_policy   = data.aws_iam_policy_document.assume_role.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "reader" {
  /*
  The authorized role gets ssm:GetParameter only on the one named parameter.
  */
  statement {
    sid       = "ReadOnlyTheLabSecret"
    effect    = "Allow"
    actions   = ["ssm:GetParameter"]
    resources = [local.parameter_arn]
  }
  /*
  KMS decryption is allowed only through the regional SSM service
  and with the matching parameter encryption context.
  */
  statement {
    sid       = "DecryptOnlyThroughSSMForThisParameter"
    effect    = "Allow"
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
  /*
  ssm:GetParameterHistory is explicitly denied.
  Parameter history can expose previous parameter values, including the current value.
  */
  statement {
    sid    = "DenyParameterHistory"
    effect = "Deny"
    actions = [
      "ssm:GetParameterHistory"
    ]
    resources = [local.parameter_arn]
  }
  # Allow Reader Role to read the secret from secretsmanager
  statement {
    sid       = "ReadOnlyLabDatabaseSecret"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [data.aws_secretsmanager_secret.database_credentials.arn]
  }
}

resource "aws_iam_role_policy" "secret_reader" {
  name   = "lab-secret-reader-policy"
  role   = aws_iam_role.secret_reader.id
  policy = data.aws_iam_policy_document.reader.json
}
