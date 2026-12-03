import boto3
import  sys
from botocore.exceptions import ClientError


REGION = "ap-south-1"
PARAMETER_NAME = "/lab/app/db-password"

def get_database_password():
    ssm = boto3.client("ssm",region_name=REGION)

    try:
        response = ssm.get_parameter(Name=PARAMETER_NAME, WithDecryption=True)
        password = response["Parameter"]["Value"]

        return password

    except ClientError as error:
        error_code = error.response["Error"]["Code"]
        print(f"Secret retrieval failed: {error_code}")
        raise

def get_parameter_history():
    ssm = boto3.client("ssm",region_name=REGION)

    try:
        response = ssm.get_parameter_history(Name=PARAMETER_NAME,WithDecryption=True)
        parameters = response["Parameters"]

        print(f"Retrieved {len(parameters)} parameter versions.")

        return parameters

    except ClientError as error:
        error_code = error.response["Error"]["Code"]
        print(f"Parmeter History access denied: {error_code}")
        raise

if __name__ == "__main__":
    try:
        password = get_database_password()


        # Demonstrate successful retrieval without exposing the secret.
        print("Database password retrieved successfully")
        print(f"Password length: {len(password)} characters.")

        # In a real application, pass password to the database client.
        del password

        parameter_history = get_parameter_history()
        print(f"Parameter History: {parameter_history}")

    except ClientError:
        sys.exit(1)
