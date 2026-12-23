#!/usr/bin/env bash
# AWS CloudShell에서 infra/bootstrap을 적용한다. 여러 번 실행해도 된다.
#
# 하는 일
#   1. 로그인한 계정을 확인한다
#   2. Terraform을 /tmp에 설치한다 (정해 둔 버전만, 체크섬이 맞을 때만)
#   3. 버킷을 만든다. 만들기 전에 Terraform이 계획을 보여주고 yes를 물어본다
#   4. 처음 한 번만, 상태 파일을 CloudShell에서 버킷으로 옮긴다
#
# 중간에 멈췄으면 같은 명령을 다시 실행한다. 이미 끝난 일은 건너뛰고 이어서 한다.
set -euo pipefail

TF_VERSION="1.17.3"
TF_SHA256_AMD64="c020da3e2b9e6ab1484119034bfe4233aa2b1669fc10e2455edded020ccd0510"
TF_SHA256_ARM64="f776c79bfd8ab9c2ddef36a2a2c27b8b44f9cd0ab56f7e6ce1e39e5884a985db"
STATE_KEY="bootstrap.tfstate" # versions.tf의 backend key와 같아야 한다

export AWS_REGION="ap-northeast-2" AWS_DEFAULT_REGION="ap-northeast-2" AWS_PAGER=""
export CHECKPOINT_DISABLE=1

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# AWS용 Terraform 플러그인이 약 800MB라 1GB뿐인 홈 폴더에는 못 둔다. 다시 받을 수 있는 것은 /tmp에 둔다.
work="/tmp/aws-llm-chat-bootstrap"
export TF_DATA_DIR="$work/data"
override="$here/backend_override.tf"

step() { printf '\n==> %s\n' "$*"; }
die() {
  trap - ERR
  printf '\n멈춤: %s\n' "$*" >&2
  exit 1
}
trap 'printf "\n중간에 멈췄어요. 위의 메시지를 확인한 뒤 같은 명령을 다시 실행하면 이어서 해요.\n" >&2' ERR
trap 'rm -f "$override"' EXIT

# S3에 있는지 물어본다. 있으면 yes, 없으면(404) no. 권한이나 네트워크 문제를 "없음"으로 잘못 읽지 않게 멈춘다.
exists() {
  local out
  if out="$(aws s3api "$@" --expected-bucket-owner "$account" 2>&1)"; then
    echo yes
  elif [[ "$out" == *"(404)"* ]]; then
    echo no
  else
    printf '%s\n' "$out" >&2
    return 1
  fi
}

# ---------------------------------------------------------------- 1. 계정
step "1/4 로그인한 AWS 계정 확인"
read -r account arn < <(aws sts get-caller-identity --query '[Account,Arn]' --output text) \
  || die "AWS 로그인을 확인하지 못했어요. CloudShell을 새로 열고 다시 실행해 주세요."
echo "계정: $account"
echo "사용자: $arn"
if [[ "$arn" == *":root" ]]; then
  die "root로 로그인했어요. 접속 포털에서 평소 사용자로 들어와 다시 실행해 주세요."
fi
bucket="aws-llm-chat-tfstate-$account"
export TF_VAR_state_bucket="$bucket"
# 버킷이 생기기 전까지 상태 파일을 두는 곳. CloudShell을 닫아도 남는 홈 폴더 안이다.
local_dir="$HOME/.aws-llm-chat-bootstrap/$account"
local_state="$local_dir/$STATE_KEY"

# ---------------------------------------------------------------- 2. Terraform 설치
step "2/4 Terraform $TF_VERSION 준비"
mkdir -p "$work/bin"
tf="$work/bin/terraform-$TF_VERSION"
if [ ! -x "$tf" ]; then
  free_mb="$(df -Pm "$work" | awk 'NR==2 {print $4}')"
  if [ "$free_mb" -lt 1500 ]; then
    die "/tmp에 빈 공간이 ${free_mb}MB뿐이에요. 1500MB가 필요해요. CloudShell의 Actions 메뉴에서 Restart AWS CloudShell을 누른 뒤 다시 실행해 주세요."
  fi
  case "$(uname -m)" in
    x86_64) arch="amd64" sum="$TF_SHA256_AMD64" ;;
    aarch64) arch="arm64" sum="$TF_SHA256_ARM64" ;;
    *) die "지원하지 않는 컴퓨터 종류예요: $(uname -m)" ;;
  esac
  zip="$work/terraform.zip"
  curl -fsSL --retry 3 -o "$zip" \
    "https://releases.hashicorp.com/terraform/$TF_VERSION/terraform_${TF_VERSION}_linux_$arch.zip"
  echo "$sum  $zip" | sha256sum -c --quiet - \
    || die "받은 Terraform 파일이 정해 둔 것과 달라서 설치하지 않았어요. 다시 실행해 주세요."
  rm -rf "$work/unzip"
  python3 -m zipfile -e "$zip" "$work/unzip"
  chmod +x "$work/unzip/terraform"
  mv "$work/unzip/terraform" "$tf" # 다 끝난 뒤에 옮겨서, 중간에 멈춰도 반쪽짜리가 남지 않는다
  rm -f "$zip"
fi
"$tf" version
cd "$here"

# ---------------------------------------------------------------- 지금 어디까지 됐는지 확인
bucket_exists="$(exists head-bucket --bucket "$bucket")"
state_in_s3=no
if [ "$bucket_exists" = yes ]; then
  state_in_s3="$(exists head-object --bucket "$bucket" --key "$STATE_KEY")"
  locked="$(exists head-object --bucket "$bucket" --key "$STATE_KEY.tflock")"
  if [ "$locked" = yes ]; then
    die "버킷에 잠금 파일이 있어요. 다른 창에서 이 스크립트가 돌고 있으면 끝날 때까지 기다려 주세요.
돌고 있는 창이 없다면 예전 실행이 끊기면서 남은 것이에요. 아래 명령으로 잠금 파일만 지우고 다시 실행하세요.
  aws s3 rm s3://$bucket/$STATE_KEY.tflock"
  fi
  if [ "$state_in_s3" = no ]; then
    old="$(aws s3api list-object-versions --bucket "$bucket" --prefix "$STATE_KEY" \
      --expected-bucket-owner "$account" --query "Versions[?Key=='$STATE_KEY'] | [0].VersionId" --output text)"
    if [ "$old" != None ]; then
      die "버킷에 상태 파일의 예전 버전만 있고 지금 파일은 지워져 있어요. 새로 만들면 안 되고 예전 버전을 되살려야 해요. Claude에게 이 메시지를 보여 주세요."
    fi
  fi
fi

# ---------------------------------------------------------------- 3. 적용
if [ "$state_in_s3" = yes ]; then
  step "3/4 버킷에 있는 상태 파일을 읽고, 코드와 다른 것만 적용"
  "$tf" init -input=false -lockfile=readonly -reconfigure -backend-config="bucket=$bucket"
  "$tf" apply
else
  step "3/4 버킷 만들기 (계획을 읽고 yes를 입력)"
  mkdir -p "$local_dir"
  # 이 파일이 있는 동안에는 versions.tf의 s3 대신 CloudShell 안의 파일에 상태를 적는다.
  printf 'terraform {\n  backend "local" {\n    path = "%s"\n  }\n}\n' "$local_state" > "$override"
  "$tf" init -input=false -lockfile=readonly -reconfigure
  # 버킷을 만들자마자 끊겨서 상태 파일에 못 적었으면, 있는 버킷을 상태 파일에 등록하고 이어서 한다.
  known="$("$tf" state list 2>/dev/null || true)"
  if [ "$bucket_exists" = yes ] && ! grep -qx 'aws_s3_bucket.state' <<< "$known"; then
    "$tf" import -input=false aws_s3_bucket.state "$bucket"
  fi
  "$tf" apply
fi

# ---------------------------------------------------------------- 4. 상태 파일 옮기기
if [ "$state_in_s3" = yes ]; then
  step "4/4 상태 파일은 이미 버킷에 있어서 옮길 것이 없어요"
else
  step "4/4 상태 파일을 버킷으로 옮기기"
  rm -f "$override"
  # 버킷에 상태 파일이 없는 것을 위에서 확인했으니, 덮어쓸 것이 없다. 그래서 다시 묻지 않고 옮긴다.
  "$tf" init -input=false -lockfile=readonly -migrate-state -force-copy -backend-config="bucket=$bucket"
fi

# 버킷에서 다시 읽어서 정말 들어갔는지 확인한다.
state_in_s3="$(exists head-object --bucket "$bucket" --key "$STATE_KEY")"
[ "$state_in_s3" = yes ] \
  || die "버킷에서 상태 파일을 찾지 못했어요. 같은 명령을 다시 실행해 주세요."
resources="$("$tf" state list)"
grep -qx 'aws_s3_bucket.state' <<< "$resources" \
  || die "버킷의 상태 파일에 버킷 기록이 없어요. Claude에게 이 메시지를 보여 주세요."
rm -rf "$local_dir" # 버킷에 잘 들어간 것을 확인했으니 CloudShell에 있던 것은 지운다

printf '\n끝났어요.\n버킷: %s\n상태 파일: %s\nTerraform이 기억하는 자원:\n%s\n' "$bucket" "$STATE_KEY" "$resources"
