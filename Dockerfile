FROM golang:1.27

WORKDIR /src

COPY app/go.mod app/go.sum ./
RUN go mod download

COPY app/ ./
RUN go build -o /kpz-app .

ENV KPZ_OSCAR=4bcdbcda
EXPOSE 5838

ENTRYPOINT ["/kpz-app"]
