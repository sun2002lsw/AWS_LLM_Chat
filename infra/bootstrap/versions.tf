# Terraform 버전, 상태 파일을 두는 곳, 만드는 리전.

terraform {
  required_version = "~> 1.17.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # 3장에서 만든 버킷에 상태 파일을 둔다. 버킷 이름에는 계정 번호가 들어가서 run.sh가 실행할 때 넣는다.
  backend "s3" {
    key          = "bootstrap.tfstate"
    region       = "ap-northeast-2"
    encrypt      = true
    use_lockfile = true # 두 실행이 동시에 상태를 고치지 못하게 한다
  }
}

provider "aws" {
  region = "ap-northeast-2" # 서울

  default_tags {
    tags = {
      project   = "aws-llm-chat"
      milestone = "M0"
      component = "github-oidc"
    }
  }
}
