# AWS_LLM_Chat

AWS 위에 웹 LLM 캐릭터 채팅 서비스를 직접 만들고 키우면서 인프라를 배우는 학습 프로젝트입니다.

- **교재:** https://sun2002lsw.github.io/AWS_LLM_Chat/ (원본은 [`textbook/`](textbook/))
- **진행 상황:** [Milestones](https://github.com/sun2002lsw/AWS_LLM_Chat/milestones), [Issues](https://github.com/sun2002lsw/AWS_LLM_Chat/issues)

## 폴더

| 폴더 | 무엇 | 누가 읽나 |
|---|---|---|
| `textbook/` | 한 장에 행위 하나, 그림 중심의 HTML 교재 | 사람 |
| `docs/ai/` | 전체 로드맵과 자세한 계획, 가격 근거 | AI |
| `docs/adr/` | 설계 결정 기록(무엇을, 왜, 다른 선택지, 비용) | 둘 다 |
| `services/` | 서비스 코드 (언어 결정 후 시작) | 둘 다 |

`infra/`(Terraform), `web/`, `loadtest/`는 그 단계에 도착했을 때 생깁니다.

## 일하는 방식

1. Issue로 할 일을 적는다.
2. Claude가 브랜치에서 작업하고 PR을 올린다.
3. PR을 읽고 머지한다. 머지가 "바꿔도 된다"는 승인이다.
