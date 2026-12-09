# Build stage runs natively on the build host and cross-compiles for the target platform.
FROM --platform=$BUILDPLATFORM golang:alpine AS builder

ARG WAITFOR_VERSION=2.2.4
ARG TARGETOS
ARG TARGETARCH

COPY ./pubsubc /pubsubc

RUN apk update \
    && apk upgrade \
    && apk add --no-cache curl git \
    && curl -vsSLo /usr/bin/wait-for \
    "https://github.com/eficode/wait-for/releases/download/v${WAITFOR_VERSION}/wait-for" \
    && chmod +x /usr/bin/wait-for \
    && CGO_ENABLED=0 GOOS=${TARGETOS} GOARCH=${TARGETARCH} go build -C /pubsubc -v

################################################################################

FROM gcr.io/google.com/cloudsdktool/google-cloud-cli:595.0.0-alpine

COPY --from=builder /usr/bin/wait-for /usr/bin
COPY --from=builder /pubsubc/pubsubc   /usr/bin
COPY                run.sh            /run.sh

ARG PUBSUB_USER=pubsub

RUN apk --update add --no-cache openjdk17-jre netcat-openbsd \
    && gcloud components install beta pubsub-emulator \
    && adduser -D ${PUBSUB_USER} \
    && chown -v ${PUBSUB_USER} /run.sh

ENV EMULATOR_PORT=8681
ENV EMULATOR_READY_PORT=8682

EXPOSE ${EMULATOR_PORT}
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s \
  CMD ["wget", "http://localhost:${EMULATOR_READY_PORT}", "||", "exit 1"]

USER ${PUBSUB_USER}

CMD ["/run.sh"]
