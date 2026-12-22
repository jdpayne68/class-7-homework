#!/usr/bin/env bash
# Project 04 Gate D4: anchor the evidence SHA-256 list in S3 Object Lock (COMPLIANCE mode, 1 day).
# Irreversible for 24h: the anchored object version cannot be deleted or shortened by anyone, including root.
set -uo pipefail
export AWS_REGION=us-east-1 AWS_DEFAULT_REGION=us-east-1
# Note: first run (2026-12-21) used one flat folder holding all Project 04 evidence; the anchored list reflects that layout.
W="$(cd "$(dirname "$0")" && pwd)"; EV=$W/evidence; STACK=seir-m3-project04-d4-anchor
[[ $(aws sts get-caller-identity --query Account --output text) == 111122223333 ]] || { echo "wrong account"; exit 1; }

echo "== 1 SHA-256 list of every evidence file"
SUMS=$EV/p04-d4-SHA256SUMS.txt
( cd $EV && find . -maxdepth 1 -type f ! -name 'p04-d4-SHA256SUMS.txt' ! -name '.DS_Store' | sed 's#^\./##' | sort | xargs shasum -a 256 ) > $SUMS
echo "   files=$(wc -l < $SUMS | tr -d ' ')  list sha256=$(shasum -a 256 $SUMS | cut -c1-16)"

echo "== 2 deploy Object Lock bucket stack"
aws cloudformation deploy --stack-name $STACK --template-file $W/infra/p04-d4-anchor.yaml --no-fail-on-empty-changeset || exit 1
B=$(aws cloudformation describe-stacks --stack-name $STACK --query "Stacks[0].Outputs[?OutputKey=='AnchorBucketName'].OutputValue|[0]" --output text)
echo "   bucket=$B"
aws s3api get-object-lock-configuration --bucket $B --query 'ObjectLockConfiguration.Rule.DefaultRetention' --output text | sed 's/^/   default retention: /'

echo "== 3 upload the list with an S3-verified SHA-256 checksum"
KEY=project04/p04-d4-SHA256SUMS-$(date -u +%Y%m%dT%H%M%SZ).txt
VID=$(aws s3api put-object --bucket $B --key $KEY --body $SUMS --checksum-algorithm SHA256 --query VersionId --output text) || exit 1
echo "   key=$KEY"; echo "   version=$VID"
aws s3api get-object-retention --bucket $B --key $KEY --version-id "$VID" --query 'Retention.[Mode,RetainUntilDate]' --output text | sed 's/^/   retention: /'

echo "== 4 tamper attempts against the locked version (each must be denied)"
try() { local r; r=$("$@" 2>&1); [[ "$r" == *AccessDenied* || "$r" == *"locked"* || "$r" == *InvalidRequest* ]] && echo "   DENIED (good): $2" || echo "   NOT DENIED: $2 -> ${r:0:160}"; }
try aws s3api delete-object --bucket $B --key $KEY --version-id "$VID"
try aws s3api put-object-retention --bucket $B --key $KEY --version-id "$VID" --retention Mode=GOVERNANCE,RetainUntilDate=$(date -u -v+1H +%Y-%m-%dT%H:%M:%SZ)
try aws s3api delete-object --bucket $B --key $KEY --version-id "$VID" --bypass-governance-retention

echo "== 5 re-verify local evidence against the anchored copy"
TMP=$(mktemp); aws s3api get-object --bucket $B --key $KEY --version-id "$VID" $TMP >/dev/null
cmp -s $TMP $SUMS && echo "   anchored list == local list"
( cd $EV && shasum -a 256 -c $TMP --quiet ) && echo "   all $(wc -l < $TMP | tr -d ' ') evidence files match the anchored hashes"
rm -f $TMP
printf '%s\n' "bucket=$B" "key=$KEY" "version=$VID" "list_sha256=$(shasum -a 256 $SUMS | cut -d' ' -f1)" > $EV/p04-d4-anchor-receipt.txt
echo "   receipt written: p04-d4-anchor-receipt.txt"
echo "D4_ANCHOR_DONE"
