# 1단계: Go 도구가 든 이미지에서 시험하고 실행 파일 하나를 만든다
FROM golang:1.27-alpine AS build
WORKDIR /src
COPY go.mod *.go ./
RUN go vet ./... && go test ./...
ARG VERSION=dev
RUN CGO_ENABLED=0 go build -ldflags "-X main.version=$VERSION" -o /api .

# 2단계: 실행 파일만 아주 작은 이미지에 옮긴다. 셸도 없고 관리자(root)로 돌지도 않는다
FROM gcr.io/distroless/static-debian13:nonroot
COPY --from=build /api /api
EXPOSE 8080
ENTRYPOINT ["/api"]
