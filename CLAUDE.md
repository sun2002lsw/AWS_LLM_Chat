# 이 저장소에서 일하는 규칙

## 문서
- 사람용 교재는 `textbook/`, AI용 문서는 `docs/ai/`에 두고 섞지 않는다.
- 교재는 textbook-chapter 스킬과 `textbook/legend.html` 범례를 따른다. 장은 그 단계에 도착했을 때 쓴다.
- 전체 계획은 `docs/ai/roadmap.md`. 단계가 바뀌면 같은 PR에서 고친다.
- 설계 결정은 `docs/adr/NNNN-제목.md`: 무엇을, 왜, 다른 선택지, 비용.

## 인프라
- 모든 리소스는 Terraform으로 만들고, `terraform destroy` 후 apply로 복구돼야 한다. 안 쓸 때 끄기 위해서다.
- 모든 리소스에 `project`, `milestone`, `component` 태그를 붙인다. 단계 끝에 예상 비용과 실제 비용을 비교해 남긴다.
- 기본 리전은 서울(ap-northeast-2).
- 새 구성 요소는 측정된 문제를 근거로 들이고, 도입 전후 부하 테스트 결과를 나란히 남긴다.
- 가격은 AWS 가격 페이지에서 확인한 것만, 확인 날짜와 함께 적는다.
