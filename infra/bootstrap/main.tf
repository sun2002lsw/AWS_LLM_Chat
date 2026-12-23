# Terraform 상태 파일을 둘 S3 버킷 하나와 그 설정 세 가지.
# Terraform은 버킷과 설정을 따로 세서, 처음 실행하면 "4 added"라고 나온다. 버킷은 하나다.

variable "state_bucket" {
  description = "상태 버킷 이름. run.sh가 aws-llm-chat-tfstate-<AWS 계정 번호>로 넣는다."
  type        = string
}

# 버킷
resource "aws_s3_bucket" "state" {
  bucket = var.state_bucket

  # 이 버킷을 지우면 Terraform이 만든 자원 목록을 잃는다. 그래서 terraform destroy를 해도 거부하게 한다.
  lifecycle {
    prevent_destroy = true
  }
}

# 설정 1. 버전 관리: 상태 파일이 바뀔 때마다 예전 것을 남겨서 되돌릴 수 있게 한다.
resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

# 설정 2. 암호화: S3가 관리하는 키(SSE-S3)로 저장할 때 암호화한다.
resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# 설정 3. 공개 차단: 누가 실수로 공개 설정을 해도 바깥에서 열 수 없게 네 가지를 모두 막는다.
resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "state_bucket" {
  description = "상태 파일이 들어 있는 버킷 이름"
  value       = aws_s3_bucket.state.id
}
