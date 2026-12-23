# GitHub Actions가 AWS 키 없이 AWS에 들어오게 한다: 신원 제공자 하나, 역할 둘, 역할마다 권한 하나.

locals {
  # 이 저장소에서 온 토큰인지 확인하는 값. @ 뒤 숫자는 GitHub가 계정과 저장소에 붙인 고유 번호다.
  # 2026-07-15 뒤에 만든 저장소의 토큰에는 이름과 번호가 함께 적힌다.
  repo = "repo:sun2002lsw@44559110/AWS_LLM_Chat@1502124762"

  # 역할마다 어떤 실행이 맡을 수 있는지
  allowed = {
    plan  = "${local.repo}:pull_request"          # PR에서 돈 실행만
    apply = "${local.repo}:ref:refs/heads/master" # master에서 돈 실행만
  }

  # 역할마다 무엇을 할 수 있는지 (AWS가 만들어 둔 권한 묶음)
  policy = {
    plan  = "arn:aws:iam::aws:policy/ReadOnlyAccess"      # 읽기만
    apply = "arn:aws:iam::aws:policy/AdministratorAccess" # 만들고 바꾸고 지우기
  }
}

# GitHub가 서명한 토큰을 AWS가 받아들이게 등록한다
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# 역할 둘: github-actions-plan, github-actions-apply
resource "aws_iam_role" "github" {
  for_each = local.allowed
  name     = "github-actions-${each.key}"

  # 신뢰 정책: 누가 이 역할을 맡을 수 있나
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = each.value
        }
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "github" {
  for_each   = local.policy
  role       = aws_iam_role.github[each.key].name
  policy_arn = each.value
}
