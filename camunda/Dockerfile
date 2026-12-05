# Camunda 7 Run (Community) empacotado em Docker.
# A imagem oficial camunda/camunda-bpm-platform saiu do Docker Hub após o fim
# de vida do Camunda 7 CE, então montamos a nossa a partir da distribuição Run.
FROM eclipse-temurin:21-jre

ARG CAMUNDA_VERSION=7.24.0
ARG CAMUNDA_MINOR=7.24

WORKDIR /camunda
RUN apt-get update && apt-get install -y --no-install-recommends curl \
 && curl -fsSL -o /tmp/run.tar.gz \
      "https://downloads.camunda.cloud/release/camunda-bpm/run/${CAMUNDA_MINOR}/camunda-bpm-run-${CAMUNDA_VERSION}.tar.gz" \
 && tar xzf /tmp/run.tar.gz -C /camunda \
 && rm /tmp/run.tar.gz \
 && apt-get purge -y curl && apt-get autoremove -y && rm -rf /var/lib/apt/lists/*

EXPOSE 8080
CMD ["./internal/run.sh", "start"]
