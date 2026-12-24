# 쓴 돈을 메일로 알려 주는 것들: 월 예산, 메일 확인용 테스트 예산, 이상 탐지.

variable "alert_email" {
  description = "알림을 받을 메일 주소. 공개 저장소라 코드에 적지 않고 GitHub Secret BUDGET_ALERT_EMAIL에서 받는다."
  type        = string
  sensitive   = true # plan 결과에 (sensitive value)로 가려진다

  validation {
    condition     = can(regex("^[^@ ]+@[^@ ]+$", var.alert_email))
    error_message = "메일 주소가 없거나 모양이 달라요. GitHub Secret BUDGET_ALERT_EMAIL을 확인해 주세요."
  }
}

data "aws_caller_identity" "current" {}

# 월 예산 $10. 실제로 쓴 돈이 50, 80, 100%를 넘거나, 이달 말 예상 금액이 100%를 넘으면 메일이 온다.
# 알려 주기만 하고 자원을 멈추지는 않는다.
resource "aws_budgets_budget" "monthly" {
  name         = "monthly"
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = "10"
  limit_unit   = "USD"

  # 크레딧이 비용을 덮어도 원래 쓴 금액으로 계산한다
  cost_types {
    include_credit = false
    include_refund = false
  }

  dynamic "notification" {
    for_each = { half = [50, "ACTUAL"], most = [80, "ACTUAL"], full = [100, "ACTUAL"], forecast = [100, "FORECASTED"] }
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value[0]
      threshold_type             = "PERCENTAGE"
      notification_type          = notification.value[1]
      subscriber_email_addresses = [var.alert_email]
    }
  }
}

# 메일이 정말 오는지 확인하는 예산. $0.0001만 넘게 써도 메일이 온다. 메일을 받으면 이 블록을 지운다.
resource "aws_budgets_budget" "mail_test" {
  name         = "mail-test"
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = "0.01"
  limit_unit   = "USD"

  cost_types {
    include_credit = false
    include_refund = false
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 1
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.alert_email]
  }
}

# 이상 탐지: 이 계정이 쓰는 돈의 평소 범위를 계산해 두고, 크게 벗어나면 알려 준다.
# 서비스별 모니터는 계정에 하나만 둘 수 있고 Cost Explorer를 켤 때 AWS가 만들어서, 여기서는 계정 전체를 본다.
resource "aws_ce_anomaly_monitor" "account" {
  name         = "account-total"
  monitor_type = "CUSTOM"
  monitor_specification = jsonencode({
    Dimensions = {
      Key    = "LINKED_ACCOUNT"
      Values = [data.aws_caller_identity.current.account_id]
    }
  })

  # AWS가 이 값을 돌려줄 때 빈 항목(null)을 덧붙여서, 그대로 두면 Terraform이 매번 바뀐 줄 알고 지웠다 다시 만든다.
  # 대상이 늘 이 계정이라 바뀔 일이 없으니, 만든 뒤에는 비교하지 않는다.
  lifecycle {
    ignore_changes = [monitor_specification]
  }
}

# 평소보다 $1 넘게 더 쓰면 하루 한 번 메일로 모아서 보낸다
resource "aws_ce_anomaly_subscription" "daily" {
  name             = "daily-email"
  frequency        = "DAILY"
  monitor_arn_list = [aws_ce_anomaly_monitor.account.arn]

  subscriber {
    type    = "EMAIL"
    address = var.alert_email
  }

  threshold_expression {
    dimension {
      key           = "ANOMALY_TOTAL_IMPACT_ABSOLUTE"
      match_options = ["GREATER_THAN_OR_EQUAL"]
      values        = ["1"]
    }
  }
}
