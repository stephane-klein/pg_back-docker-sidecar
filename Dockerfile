# syntax=docker/dockerfile:1

FROM --platform=${BUILDPLATFORM:-linux/amd64} golang:1.26-alpine3.22 AS build-stage

ARG TARGETOS=linux
ARG TARGETARCH=amd64

ARG SUPERCRONIC_VERSION=0.2.33
ARG PG_BACK_VERSION=2.6.0

RUN apk add --no-cache git zip curl \
# Install supercronic
&& curl -fsSLO "https://github.com/aptible/supercronic/releases/download/v${SUPERCRONIC_VERSION}/supercronic-${TARGETOS}-${TARGETARCH}" \
&& mv "supercronic-${TARGETOS}-${TARGETARCH}" "/tmp/supercronic"

WORKDIR /go

RUN git clone --depth 1 --branch "v${PG_BACK_VERSION}" https://github.com/orgrim/pg_back.git \
 && cd pg_back \
 && CGO_ENABLED=0 go build -ldflags="-w -s" -o /go/bin/pg_back .

# Alpine stopped packaging postgresql15-client after v3.20: the binaries are
# taken from that branch and run against the libpq of the runtime image.
FROM alpine:3.20 AS pg15

RUN apk add --no-cache postgresql15-client

FROM alpine:3.22

# pg_back needs pg_dump, and pg_dump can only dump a server of the same or of
# an older major version: one PostgreSQL client is installed per supported
# version and entrypoint.sh exposes the one selected by POSTGRES_VERSION.
# postgresql18-client and postgresql19-client are only packaged in edge until
# they land in a stable branch.
RUN echo "@edge https://dl-cdn.alpinelinux.org/alpine/edge/main" >> /etc/apk/repositories \
 && apk add --no-cache \
    bash \
    gomplate \
    aws-cli \
    postgresql16-client \
    postgresql17-client \
    postgresql18-client@edge \
    postgresql19-client@edge

COPY --from=pg15 /usr/libexec/postgresql15 /usr/libexec/postgresql15

COPY --from=build-stage --chmod=0755 /tmp/supercronic /usr/local/bin/supercronic
COPY --from=build-stage --chmod=0755 /go/bin/pg_back /usr/local/bin/pg_back

COPY ./pg_back.conf.tmpl /pg_back.conf.tmpl
COPY --chmod=0755 ./entrypoint.sh /entrypoint.sh

ENV POSTGRES_VERSION=17
ENV POSTGRES_HOST="postres"
ENV POSTGRES_PORT="5432"
ENV POSTGRES_USER="postgres"
ENV POSTGRES_DB="postgres"
ENV POSTGRES_PASSWORD="password"

# Daily
ENV BACKUP_CRON="0 3 * * *"
ENV DISABLE_CRON="false"

ENTRYPOINT [ "/entrypoint.sh" ]
