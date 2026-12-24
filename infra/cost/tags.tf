# 청구서를 태그로 나눠 볼 수 있게 켠다. 태그를 자원에 붙이는 것은 versions.tf의 default_tags가 한다.
# AWS의 태그 목록에 아직 없는 키를 켜려고 하면 실패한다. 태그를 처음 붙이고 최대 24시간 기다려야 목록에 뜬다.
resource "aws_ce_cost_allocation_tag" "this" {
  for_each = toset(["project", "milestone", "component"])
  tag_key  = each.value
  status   = "Active"
}
