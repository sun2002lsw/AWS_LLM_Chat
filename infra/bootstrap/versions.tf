# 어떤 버전의 Terraform을 쓰고, 상태 파일을 어디에 두고, 어느 리전에 만드는지 정한다.

terraform {
  required_version = "~> 1.17.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # 상태 파일을 두는 곳. 버킷 이름에는 AWS 계정 번호가 들어가서 여기 적지 않고, run.sh가 실행할 때 넣는다.
  # 맨 처음에는 이 버킷이 아직 없어서, run.sh가 잠깐 CloudShell 안의 파일을 쓰다가 여기로 옮긴다.
  backend "s3" {
    key          = "bootstrap.tfstate"
    region       = "ap-northeast-2"
    encrypt      = true
    use_lockfile = true # 두 실행이 동시에 상태를 고치지 못하게 버킷에 잠금 파일을 둔다
  }
}

provider "aws" {
  region = "ap-northeast-2" # 서울

  # 이 코드가 만드는 자원 중 태그를 붙일 수 있는 것에는 모두 이 태그가 붙는다.
  default_tags {
    tags = {
      project   = "aws-llm-chat"
      milestone = "M0"
      component = "bootstrap"
    }
  }
}
