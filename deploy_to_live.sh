set -a
source .env
set +a
export AWS="aws --region $AWS_REGION --profile drfriendless --output text --no-cli-pager"

# deploy the stack
cdk deploy --profile drfriendless --require-approval never
success=$?
if [ $success -eq 0 ]; then
    # upload files to S3
    $AWS s3 sync ./dist s3://$LIVE_BUCKET/
else
    echo Stack failed, not proceeding.
fi
exit $success