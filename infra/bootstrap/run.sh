#!/usr/bin/env bash
# AWS CloudShell에서 infra/bootstrap을 적용한다. 다시 실행해도 된다: 이미 만든 것은 그대로 둔다.
set -euo pipefail

version="1.17.3"
sha256="c020da3e2b9e6ab1484119034bfe4233aa2b1669fc10e2455edded020ccd0510" # linux_amd64
export AWS_REGION="ap-northeast-2" AWS_PAGER="" CHECKPOINT_DISABLE=1

die() {
  printf '\n멈춤: %s\n' "$*" >&2
  exit 1
}

echo "==> 1/3 3장에서 만든 버킷 확인"
account="$(aws sts get-caller-identity --query Account --output text)" || die "AWS 로그인을 확인하지 못했어요."
bucket="llm-chat-tfstate-$account-ap-northeast-2-an"
versioning="$(aws s3api get-bucket-versioning --bucket "$bucket" --query Status --output text)" \
  || die "$bucket 버킷을 읽지 못했어요. 버킷 이름과 로그인한 계정을 확인해 주세요."
[ "$versioning" = Enabled ] \
  || die "버킷의 버전 관리가 꺼져 있어요. S3 > $bucket > Properties > Bucket Versioning > Edit > Enable로 켜고 다시 실행해 주세요."
echo "$bucket (버전 관리 켜짐)"

echo "==> 2/3 Terraform $version 준비"
# AWS용 플러그인이 약 800MB라 1GB뿐인 홈 폴더 대신 /tmp에 받는다
work="/tmp/aws-llm-chat"
mkdir -p "$work"
export TF_DATA_DIR="$work/data"
curl -fsSL -o "$work/tf.zip" "https://releases.hashicorp.com/terraform/$version/terraform_${version}_linux_amd64.zip"
echo "$sha256  $work/tf.zip" | sha256sum -c --quiet - || die "받은 Terraform 파일이 정해 둔 것과 달라요."
python3 -m zipfile -e "$work/tf.zip" "$work"
chmod +x "$work/terraform"

echo "==> 3/3 적용 (계획을 읽고 yes를 입력)"
cd "$(dirname "$0")"
"$work/terraform" init -input=false -lockfile=readonly -reconfigure -backend-config="bucket=$bucket"
"$work/terraform" apply
