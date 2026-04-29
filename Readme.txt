
 $env:AWS_SHARED_CREDENTIALS_FILE="C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\.aws\credentials"
 $env:AWS_PROFILE="iq-dev"
 aws s3 ls --profile iq-dev


aws iam attach-user-policy --user-name <Your-User-Name> --policy-arn <ARN-of-the-Policy>

