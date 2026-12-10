#!/usr/bin/env sh
set -eu

: "${AWS_REGION:=us-east-1}"

# Not idempotent: re-running after a partial failure errors at create-bucket. Regions other than
# us-east-1 also need --create-bucket-configuration LocationConstraint.
ACCOUNT_ID=$(aws sts get-caller-identity --query "Account" --output text)
BUCKET_NAME="shipgate-tfstate-${ACCOUNT_ID}"
TABLE_NAME="shipgate-tfstate-lock"

echo "Creating remote state bucket: ${BUCKET_NAME}"
aws s3api create-bucket --bucket "${BUCKET_NAME}" --region "${AWS_REGION}"
aws s3api put-bucket-versioning --bucket "${BUCKET_NAME}" --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket "${BUCKET_NAME}" --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws s3api put-public-access-block --bucket "${BUCKET_NAME}" --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

echo "Creating state lock table: ${TABLE_NAME}"
aws dynamodb create-table \
    --table-name "${TABLE_NAME}" \
    --attribute-definitions AttributeName=LockID,AttributeType=S \
    --key-schema AttributeName=LockID,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST

echo ""
echo "Backend ready. Now edit infra/backend.tf:"
echo "  bucket = \"${BUCKET_NAME}\""
echo "  region = \"${AWS_REGION}\""
echo "Then run: cd infra && terraform init"
