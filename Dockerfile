# Lombok 1.18.28 does not support JDK 21, so build with the same JDK 17 as CI.
FROM maven:3.9-eclipse-temurin-17 AS build

WORKDIR /build
COPY pom.xml ./
COPY src ./src
RUN mvn -B clean package spring-boot:repackage

FROM eclipse-temurin:17-jre

# sqlite3 is used for online backups and integrity checks of the bot database.
RUN apt-get update \
    && apt-get install -y --no-install-recommends sqlite3 \
    && rm -rf /var/lib/apt/lists/* \
    && install -d -o 1000 -g 1000 /data

WORKDIR /app
COPY --from=build /build/target/sun_tan_bot-1.0-SNAPSHOT.jar ./app.jar

ENV ENV_DB_URL=jdbc:sqlite:/data/suntan.db \
    JAVA_TOOL_OPTIONS="-Xms64m -Xmx128m -XX:+UseSerialGC -XX:MaxMetaspaceSize=128m -XX:+ExitOnOutOfMemoryError"

USER 1000:1000
VOLUME /data
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
