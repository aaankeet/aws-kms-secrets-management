# AWS KMS & Secure Secrets Management with IAM, Parameter Store, Secrets Manager, and Terraform

## Project Overview

This project demonstrates how to securely store, encrypt, retrieve, and audit application credentials using AWS security services.

The scenario simulates an application that requires database credentials at runtime. Instead of hardcoding passwords in source code or configuration files, the application retrieves them securely from AWS Systems Manager Parameter Store or AWS Secrets Manager.

Access is controlled through IAM roles and least-privilege policies. Unauthorized identities are denied access, while CloudTrail records successful and unsuccessful retrieval attempts for auditing.

**The primary objective was to implement and validate secure secrets management using AWS-native services and Infrastructure as Code.**

## Architecture

**AWS services and technologies used:**

- AWS KMS – Encryption and decryption of sensitive values.
- AWS Systems Manager Parameter Store – SecureString parameter storage.
- AWS Secrets Manager – Secure credential storage and version management.
- AWS IAM – Role-based access control and least-privilege permissions.
- AWS CloudTrail – API activity auditing.
- AWS CLI – Resource management and security validation.
- Python and Boto3 – Secure application-side credential retrieval.
- Terraform – Infrastructure provisioning and IAM policy management.

### Architecture Flow

1. A user assumes an authorized or unauthorized IAM role.
2. The Python application requests credentials from Parameter Store or Secrets Manager.
3. IAM evaluates whether the assumed role has the required permissions.
4. AWS decrypts the stored value using the applicable AWS-managed KMS key when authorized.
5. The application receives the credential without printing the password.
6. CloudTrail records the API activity, including denied retrieval attempts.

## Implementation Details

### 1. AWS Systems Manager Parameter Store

- Created a SecureString parameter:
  - Parameter name: `/lab/app/db-password`
  - Parameter type: `SecureString`
  - Encryption key: AWS-managed `alias/aws/ssm`
  - Tier: Standard
- Configured an IAM role with permission to retrieve the specific parameter.
- Restricted `kms:Decrypt` using:
  - `kms:ViaService`
  - `kms:EncryptionContext:PARAMETER_ARN`
- Explicitly denied `ssm:GetParameterHistory` to demonstrate additional access restrictions.

### 2. AWS Secrets Manager

- Created a dummy database credentials secret:
  - Secret name: `lab/database/credentials`
- Stored username and password as a JSON secret.
- Created a new secret version to demonstrate version management.
- Verified the `AWSCURRENT` staging label.
- Configured the authorized IAM role with `secretsmanager:GetSecretValue` permission scoped to the specific secret ARN.
- Did not enable automatic rotation or create a customer-managed KMS key.

### 3. IAM Least-Privilege Access Control

Created two IAM roles:

| IAM role | Access |
|---|---|
| `lab-secret-reader` | Authorized to retrieve the configured SSM parameter and Secrets Manager secret |
| `lab-unauthorized-reader-role` | No permission to retrieve either credential |

The authorized role received only the permissions required for the lab.

The unauthorized role was used to validate that AWS denies credential retrieval when the required permissions are absent.

### 4. Python Application with Boto3

Developed a Python application that retrieves credentials from both services.

The application:

- Uses Boto3 to communicate with AWS services.
- Retrieves SecureString parameters with decryption enabled.
- Retrieves Secrets Manager credentials using the `AWSCURRENT` version stage.
- Parses the Secrets Manager JSON response.
- Displays retrieval status and non-sensitive metadata.
- Never prints the actual database password.

### 5. CloudTrail Auditing

Used AWS CloudTrail event history to verify API activity.

Validated the following events:

- `GetParameter`
- `GetParameterHistory`
- `GetSecretValue`

Confirmed that CloudTrail recorded both successful retrievals and denied access attempts, including the identity associated with the request and the relevant error information for denied operations.

## Security Testing and Results

| Test scenario | Expected result | Actual result |
|---|---|---|
| Authorized IAM role retrieves Parameter Store SecureString | Access granted | PASS |
| Unauthorized IAM role retrieves Parameter Store parameter | Access denied | PASS |
| Authorized role retrieves Secrets Manager secret | Access granted | PASS |
| Unauthorized role retrieves Secrets Manager secret | Access denied | PASS |
| Authorized role accesses parameter history | Explicit deny | PASS |
| CloudTrail records successful retrieval | Event recorded | PASS |
| CloudTrail records denied retrieval | Event recorded with access-denied information | PASS |
| Python application retrieves credentials from both services | Successful retrieval | PASS |
| Python application runs under unauthorized role | Retrieval denied | PASS |

### Proof of Work

| Authorized access (allowed) | Unauthorized access (denied) |
|---|---|
| ![Authorized Parameter Store retrieval](screenshots/authorized-reader-test.png) | ![Parameter Store access denied](screenshots/AccessDenied.png) |
| ![Secrets Manager authorized](screenshots/secretsmanager-authorized-test.png) | ![Secrets Manager unauthorized](screenshots/secretsmanager-unauthorized-role-test.png) |
| ![App retrieves secret successfully](screenshots/secrets-manager-app-test-success.png) | ![App denied under unauthorized role](screenshots/secrets-manager-app-test-access-denied.png) |

**Explicit deny on parameter history** (validates the `GetParameterHistory` restriction):

![Parameter history explicitly denied](screenshots/authorized-history-test.png)

## Parameter Store vs. Secrets Manager

| Feature | Parameter Store | Secrets Manager |
|---|---|---|
| Primary purpose | Configuration and parameter storage | Dedicated secrets management |
| Encryption | SecureString with KMS | KMS encryption |
| Versioning | Parameter versions | Secret versions and staging labels |
| Automatic rotation | Not built in as a native managed rotation workflow | Supported through rotation configuration and Lambda |
| Secret retrieval | `GetParameter` | `GetSecretValue` |
| IAM access control | Supported | Supported |
| Typical use case | Application configuration and sensitive parameters | Database credentials, API keys, and application secrets |
| Pricing | Standard parameters have no additional Parameter Store charge | Per-secret and API usage charges apply |

**Key takeaway:** Parameter Store is suitable for configuration management and encrypted parameters, while Secrets Manager provides dedicated capabilities for managing sensitive credentials, including managed rotation workflows.

## What I Learned / Gained

Through this project, I gained practical experience with:

1. **AWS KMS and encryption:** Understood how AWS-managed KMS keys protect sensitive values at rest and how authorized services retrieve decrypted values.

2. **Secure secrets management:** Learned how to store application credentials securely instead of hardcoding them in source code.

3. **IAM least privilege:** Implemented role-based permissions scoped to individual resources rather than granting broad access.

4. **IAM explicit deny:** Understood how explicit deny statements prevent access even when other permissions might otherwise allow it.

5. **KMS encryption context:** Learned how to restrict decryption permissions using service-specific conditions and parameter encryption context.

6. **AWS Secrets Manager versioning:** Explored secret versions and staging labels, including `AWSCURRENT`.

7. **Python and Boto3 integration:** Built an application that retrieves sensitive credentials dynamically from AWS services.

8. **CloudTrail auditing:** Verified successful and denied API requests and understood how AWS records identity and access activity.

9. **Terraform and Infrastructure as Code:** Provisioned IAM roles and policies through reusable Terraform configuration.

10. **Practical security validation:** Tested both authorized and unauthorized access paths instead of relying only on successful deployment.

## Security Considerations and Limitations

- Used dummy credentials exclusively; no production secrets were stored.
- Used AWS-managed KMS keys rather than customer-managed keys.
- Automatic Secrets Manager rotation was not configured or tested.
- Secrets Manager cross-account access was outside the project scope.
- The application does not connect to an actual database; it demonstrates secure credential retrieval.
- Credentials are not printed to application output, but deleting Python variables does not guarantee secure memory erasure.
- CloudTrail event history was used for validation; a production deployment should also consider centralized, protected, long-term audit-log storage and alerting.
- IAM policies were designed for this lab and should be reviewed and adapted before production use.

## Cost Management

The project was designed to minimize AWS costs.

- Used Standard Parameter Store.
- Used AWS-managed KMS keys.
- Avoided EC2, RDS, and continuously running compute resources.
- Did not enable automatic secret rotation.
- Avoided customer-managed KMS keys.
- Used a short-lived Secrets Manager test secret.

Actual charges depend on account usage, API requests, and applicable AWS pricing. Resources should be deleted after testing.

## Repository Structure

```text
aws-kms-secrets-management/
│
├── terraform/
│   ├── providers.tf
│   └── main.tf
│
├── scripts 
│   ├── app.py
│   └──secrets_manager_app.py
└── README.md
```

## Conclusion

This project demonstrates a practical AWS secrets management implementation using KMS, Systems Manager Parameter Store, Secrets Manager, IAM, CloudTrail, Python, and Terraform.

The most important outcome was successfully validating both authorized and unauthorized access paths and confirming that CloudTrail records the resulting API activity.

It strengthened my understanding of AWS encryption, identity and access management, secure application design, and cloud security auditing.

**Project status: Implemented and tested.**
