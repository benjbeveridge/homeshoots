#!/bin/bash
# AWS Setup Script for Portfolio Deployment
# Run these commands after configuring AWS CLI with: aws configure

set -e

# Configuration - modify these if needed
AWS_REGION="us-east-1"
ECR_REPO_NAME="portfolio"
APP_RUNNER_SERVICE_NAME="portfolio"
IAM_USER_NAME="github-actions-deployer"

echo "=========================================="
echo "AWS Portfolio Deployment Setup"
echo "=========================================="
echo ""
echo "Prerequisites:"
echo "  1. AWS CLI installed (brew install awscli)"
echo "  2. AWS CLI configured (aws configure)"
echo ""

# Get AWS Account ID
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
echo "Using AWS Account: $ACCOUNT_ID"
echo "Region: $AWS_REGION"
echo ""

# Step 1: Create ECR Repository
echo "Step 1: Creating ECR Repository..."
aws ecr create-repository \
    --repository-name "$ECR_REPO_NAME" \
    --region "$AWS_REGION" \
    --image-scanning-configuration scanOnPush=true \
    2>/dev/null || echo "  Repository already exists"

ECR_URI="$ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/$ECR_REPO_NAME"
echo "  ECR Repository URI: $ECR_URI"
echo ""

# Step 2: Create IAM Policy for GitHub Actions
echo "Step 2: Creating IAM Policy for GitHub Actions..."
POLICY_ARN="arn:aws:iam::$ACCOUNT_ID:policy/GitHubActionsDeployPolicy"

cat > /tmp/github-actions-policy.json << 'POLICY'
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "ECRAuth",
            "Effect": "Allow",
            "Action": [
                "ecr:GetAuthorizationToken"
            ],
            "Resource": "*"
        },
        {
            "Sid": "ECRPush",
            "Effect": "Allow",
            "Action": [
                "ecr:BatchCheckLayerAvailability",
                "ecr:GetDownloadUrlForLayer",
                "ecr:BatchGetImage",
                "ecr:InitiateLayerUpload",
                "ecr:UploadLayerPart",
                "ecr:CompleteLayerUpload",
                "ecr:PutImage"
            ],
            "Resource": "arn:aws:ecr:*:*:repository/portfolio"
        },
        {
            "Sid": "AppRunner",
            "Effect": "Allow",
            "Action": [
                "apprunner:ListServices",
                "apprunner:StartDeployment",
                "apprunner:DescribeService"
            ],
            "Resource": "*"
        }
    ]
}
POLICY

aws iam create-policy \
    --policy-name GitHubActionsDeployPolicy \
    --policy-document file:///tmp/github-actions-policy.json \
    2>/dev/null || echo "  Policy already exists"
echo "  Policy created: GitHubActionsDeployPolicy"
echo ""

# Step 3: Create IAM User for GitHub Actions
echo "Step 3: Creating IAM User for GitHub Actions..."
aws iam create-user --user-name "$IAM_USER_NAME" 2>/dev/null || echo "  User already exists"
aws iam attach-user-policy \
    --user-name "$IAM_USER_NAME" \
    --policy-arn "$POLICY_ARN" \
    2>/dev/null || echo "  Policy already attached"

echo "  Creating access keys..."
ACCESS_KEYS=$(aws iam create-access-key --user-name "$IAM_USER_NAME" 2>/dev/null || echo "")

if [ -n "$ACCESS_KEYS" ]; then
    AWS_ACCESS_KEY_ID=$(echo "$ACCESS_KEYS" | jq -r '.AccessKey.AccessKeyId')
    AWS_SECRET_ACCESS_KEY=$(echo "$ACCESS_KEYS" | jq -r '.AccessKey.SecretAccessKey')

    echo ""
    echo "=========================================="
    echo "IMPORTANT: Save these credentials!"
    echo "=========================================="
    echo ""
    echo "Add these as GitHub Repository Secrets:"
    echo "  Settings > Secrets and variables > Actions > New repository secret"
    echo ""
    echo "  AWS_ACCESS_KEY_ID: $AWS_ACCESS_KEY_ID"
    echo "  AWS_SECRET_ACCESS_KEY: $AWS_SECRET_ACCESS_KEY"
    echo ""
    echo "(These will only be shown once!)"
    echo ""
else
    echo "  Access keys already exist. Delete old keys first if you need new ones."
fi

# Step 4: Create App Runner Access Role
echo "Step 4: Creating App Runner ECR Access Role..."

cat > /tmp/apprunner-trust-policy.json << 'TRUST'
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Effect": "Allow",
            "Principal": {
                "Service": "build.apprunner.amazonaws.com"
            },
            "Action": "sts:AssumeRole"
        }
    ]
}
TRUST

aws iam create-role \
    --role-name AppRunnerECRAccessRole \
    --assume-role-policy-document file:///tmp/apprunner-trust-policy.json \
    2>/dev/null || echo "  Role already exists"

aws iam attach-role-policy \
    --role-name AppRunnerECRAccessRole \
    --policy-arn arn:aws:iam::aws:policy/service-role/AWSAppRunnerServicePolicyForECRAccess \
    2>/dev/null || echo "  Policy already attached"

ACCESS_ROLE_ARN="arn:aws:iam::$ACCOUNT_ID:role/AppRunnerECRAccessRole"
echo "  Role ARN: $ACCESS_ROLE_ARN"
echo ""

# Step 5: Build and push initial image
echo "Step 5: Building and pushing initial Docker image..."
echo "  (This is required before creating App Runner service)"

# Login to ECR
aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"

# Build and push
docker build -t "$ECR_REPO_NAME" .
docker tag "$ECR_REPO_NAME:latest" "$ECR_URI:latest"
docker push "$ECR_URI:latest"

echo "  Image pushed successfully!"
echo ""

# Step 6: Create App Runner Service
echo "Step 6: Creating App Runner Service..."

# Generate a secret key base for Phoenix
SECRET_KEY_BASE=$(openssl rand -base64 64 | tr -d '\n')

cat > /tmp/apprunner-config.json << CONFIG
{
    "ServiceName": "$APP_RUNNER_SERVICE_NAME",
    "SourceConfiguration": {
        "AuthenticationConfiguration": {
            "AccessRoleArn": "$ACCESS_ROLE_ARN"
        },
        "AutoDeploymentsEnabled": false,
        "ImageRepository": {
            "ImageIdentifier": "$ECR_URI:latest",
            "ImageRepositoryType": "ECR",
            "ImageConfiguration": {
                "Port": "4000",
                "RuntimeEnvironmentVariables": {
                    "PHX_HOST": "WILL_BE_SET_AFTER_CREATION",
                    "SECRET_KEY_BASE": "$SECRET_KEY_BASE",
                    "MIX_ENV": "prod"
                }
            }
        }
    },
    "InstanceConfiguration": {
        "Cpu": "0.25 vCPU",
        "Memory": "0.5 GB"
    },
    "HealthCheckConfiguration": {
        "Protocol": "HTTP",
        "Path": "/",
        "Interval": 10,
        "Timeout": 5,
        "HealthyThreshold": 1,
        "UnhealthyThreshold": 5
    }
}
CONFIG

SERVICE_RESPONSE=$(aws apprunner create-service \
    --cli-input-json file:///tmp/apprunner-config.json \
    --region "$AWS_REGION" 2>/dev/null || echo "")

if [ -n "$SERVICE_RESPONSE" ]; then
    SERVICE_URL=$(echo "$SERVICE_RESPONSE" | jq -r '.Service.ServiceUrl')
    SERVICE_ARN=$(echo "$SERVICE_RESPONSE" | jq -r '.Service.ServiceArn')

    echo "  Service created!"
    echo "  Service ARN: $SERVICE_ARN"
    echo ""
    echo "  Waiting for service to be ready (this takes 2-5 minutes)..."

    # Wait for service to be running
    aws apprunner wait service-running \
        --service-arn "$SERVICE_ARN" \
        --region "$AWS_REGION" 2>/dev/null || true

    # Get the final URL
    SERVICE_INFO=$(aws apprunner describe-service --service-arn "$SERVICE_ARN" --region "$AWS_REGION")
    SERVICE_URL=$(echo "$SERVICE_INFO" | jq -r '.Service.ServiceUrl')

    echo ""
    echo "=========================================="
    echo "Setup Complete!"
    echo "=========================================="
    echo ""
    echo "Your app is now live at:"
    echo "  https://$SERVICE_URL"
    echo ""
    echo "IMPORTANT: Update the PHX_HOST environment variable:"
    echo "  1. Go to AWS Console > App Runner > portfolio"
    echo "  2. Click 'Configuration' tab"
    echo "  3. Edit 'Service settings'"
    echo "  4. Set PHX_HOST to: $SERVICE_URL"
    echo "  5. Save and deploy"
    echo ""
else
    echo "  Service may already exist or there was an error."
    echo "  Check AWS Console: https://console.aws.amazon.com/apprunner"
fi

echo ""
echo "=========================================="
echo "GitHub Secrets Needed"
echo "=========================================="
echo ""
echo "Add these secrets to your GitHub repository:"
echo "  Settings > Secrets and variables > Actions"
echo ""
echo "  AWS_ACCESS_KEY_ID     - (shown above if new user was created)"
echo "  AWS_SECRET_ACCESS_KEY - (shown above if new user was created)"
echo ""
echo "The GitHub Action will automatically deploy on push to main!"
echo ""

# Cleanup temp files
rm -f /tmp/github-actions-policy.json /tmp/apprunner-trust-policy.json /tmp/apprunner-config.json
