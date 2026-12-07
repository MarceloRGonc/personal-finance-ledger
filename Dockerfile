FROM node:26-slim AS assets

WORKDIR /build/frontend

COPY frontend/package.json frontend/package-lock.json ./

RUN npm ci --ignore-scripts

COPY frontend/src ./src

COPY src/main/resources/templates /build/src/main/resources/templates

COPY src/main/resources/static/js/app.js /build/src/main/resources/static/js/app.js

RUN npm run build

FROM maven:3.10.0-eclipse-temurin-27@sha256:a83dca2f65c72ace081f55a63231adbd6d88741caa4fdc68f7d5c9e450d1070c AS build

WORKDIR /build

COPY pom.xml .

RUN mvn -B -q dependency:go-offline

COPY src ./src

COPY --from=assets /build/src/main/resources/static ./src/main/resources/static

RUN mvn -B -q package -DskipTests \
    && mkdir -p /out/data /out/sqlite-native

FROM gcr.io/distroless/java25-debian13:nonroot@sha256:4618e7a1a1f5177222985347e1ffd503076f6be5837b89c8fd02800bd8551bde

WORKDIR /app

COPY --from=build --chown=65532:65532 /build/target/*.jar app.jar

COPY --from=build --chown=65532:65532 /out/data /app/data

COPY --from=build --chown=65532:65532 /out/sqlite-native /sqlite-native

ENV FINANCE_DATA_DIR=/app/data \
    SERVER_ADDRESS=0.0.0.0 \
    FINANCE_BACKUP_DIR=/app/data/backups

EXPOSE 8080

VOLUME /app/data

ENTRYPOINT ["/usr/bin/java", "-XX:MaxRAMPercentage=75", "-XX:+ExitOnOutOfMemoryError", "--enable-native-access=ALL-UNNAMED", "-Dorg.sqlite.tmpdir=/sqlite-native", "-jar", "/app/app.jar"]