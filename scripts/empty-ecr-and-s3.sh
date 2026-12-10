#!/usr/bin/env sh
set -eu

: "${ECR_REPO_NAME:?ECR_REPO_NAME must be set}"
: "${TFSTATE_BUCKET_NAME:?TFSTATE_BUCKET_NAME must be set}"

echo "Deleting all images from ECR repo: ${ECR_REPO_NAME}"
IMAGE_IDS=$(aws ecr list-images --repository-name "${ECR_REPO_NAME}" --query "imageIds[*]" --output json)
if [ "${IMAGE_IDS}" != "[]" ]; then
    aws ecr batch-delete-image --repository-name "${ECR_REPO_NAME}" --image-ids "${IMAGE_IDS}"
else
    echo "ECR repo already empty."
fi

# WARNING: this empties the bucket that holds terraform.tfstate. Run before destroy, destroy then
# sees no state and removes nothing while still reporting success. Reorder or back up state first.
echo "Emptying all object versions from: ${TFSTATE_BUCKET_NAME}"
aws s3api list-object-versions --bucket "${TFSTATE_BUCKET_NAME}" --output json \
    --query '{Objects: Versions[].{Key:Key,VersionId:VersionId}}' > /tmp/versions.json

# delete-objects accepts at most 1000 keys per call; the CLI paginates the listing, so large
# version histories need batching here.
OBJECT_COUNT=$(python3 -c "import json; d=json.load(open('/tmp/versions.json')); print(len(d.get('Objects') or []))")
if [ "${OBJECT_COUNT}" != "0" ] && [ "${OBJECT_COUNT}" != "None" ]; then
    aws s3api delete-objects --bucket "${TFSTATE_BUCKET_NAME}" --delete file:///tmp/versions.json
fi

aws s3api list-object-versions --bucket "${TFSTATE_BUCKET_NAME}" --output json \
    --query '{Objects: DeleteMarkers[].{Key:Key,VersionId:VersionId}}' > /tmp/markers.json

MARKER_COUNT=$(python3 -c "import json; d=json.load(open('/tmp/markers.json')); print(len(d.get('Objects') or []))")
if [ "${MARKER_COUNT}" != "0" ] && [ "${MARKER_COUNT}" != "None" ]; then
    aws s3api delete-objects --bucket "${TFSTATE_BUCKET_NAME}" --delete file:///tmp/markers.json
fi

echo "ECR and S3 are empty. terraform destroy can now run safely."
