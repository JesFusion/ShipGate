# Bucket and lock table are created by scripts/bootstrap-backend.sh, not Terraform, so destroy never
# removes them. Edit the bucket name before running init.
terraform {
  backend "s3" {
    bucket         = "shipgate-tfstate-REPLACE-WITH-YOUR-ACCOUNT-ID"
    key            = "shipgate/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "shipgate-tfstate-lock"
    encrypt        = true
  }
}
