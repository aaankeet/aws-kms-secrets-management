
import boto3
import json
from botocore.exceptions import ClientError

REGION = "ap-south-1"

PARAMETER_NAME = "/lab/app/db-password"
SECRET_NAME = "lab/database/credentials"


def get_from_parameter_store():
    ssm = boto3.client("ssm", region_name=REGION)

    response = ssm.get_parameter(
        Name=PARAMETER_NAME,
        WithDecryption=True
    )

    return response["Parameter"]["Value"]


def get_from_secrets_manager():
    secrets = boto3.client("secretsmanager", region_name=REGION)

    response = secrets.get_secret_value(
        SecretId=SECRET_NAME,
        VersionStage="AWSCURRENT"
    )

    return json.loads(response["SecretString"])


if __name__ == "__main__":
    try:
        print("Testing AWS Systems Manager Parameter Store...")
        parameter_password = get_from_parameter_store()
        print("Parameter Store retrieval successful.")
        print(f"Retrieved value length: {len(parameter_password)}")

        del parameter_password

        print("\nTesting AWS Secrets Manager...")
        credentials = get_from_secrets_manager()
        print("Secrets Manager retrieval successful.")
        print(f"Username retrieved: {credentials['username']}")
        print(f"Password length: {len(credentials['password'])}")

        del credentials

    except ClientError as error:
        print("AWS access error:", error.response["Error"]["Code"])
        raise
