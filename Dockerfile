ARG GO_VERSION=1.27.5
ARG ALPINE_VERSION=3.25

# Cross-compile on the build host instead of emulating each target with QEMU.
# The binary needs cgo (mattn/go-sqlite3), and compiling sqlite under emulation
# for arm/v6 and arm/v7 took ~40 minutes whenever the build cache was cold.
FROM --platform=$BUILDPLATFORM tonistiigi/xx:1.10.0@sha256:40fe21f44bb8cddf1eb1226db190d0a984118f62ee02a91b77d99448d28264a6 AS xx

FROM --platform=$BUILDPLATFORM golang:${GO_VERSION}-alpine${ALPINE_VERSION} AS builder

COPY --from=xx /usr/bin/xx-* /usr/bin/
RUN apk add --no-cache clang lld git && \
    mkdir -p /api
WORKDIR /api

COPY go.mod .
COPY go.sum .
RUN go mod download

ARG TARGETPLATFORM
RUN xx-apk add --no-cache gcc musl-dev

COPY . .
ENV CGO_ENABLED=1
RUN xx-go build -o ./app ./main.go && \
    xx-verify ./app

FROM alpine:${ALPINE_VERSION}

LABEL org.opencontainers.image.source="https://github.com/SimplicityGuy/podgrab"

ENV CONFIG=/config
ENV DATA=/assets
ENV UID=998
ENV PID=100
ENV GIN_MODE=release
VOLUME ["/config", "/assets"]
RUN apk add --no-cache ca-certificates
RUN mkdir -p /config; \
    mkdir -p /assets; \
    mkdir -p /api

RUN chmod 777 /config; \
    chmod 777 /assets

WORKDIR /api
COPY --from=builder /api/app .
COPY client ./client
COPY webassets ./webassets

EXPOSE 8080

ENTRYPOINT ["./app"]
