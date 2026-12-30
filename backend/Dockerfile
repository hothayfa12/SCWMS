
FROM maven:3.9-eclipse-temurin-21 AS build

WORKDIR /app

COPY pom.xml .
RUN mvn -B dependency:go-offline

COPY src ./src

RUN mvn -B clean package

FROM eclipse-temurin:21-jre

WORKDIR /app

RUN apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system scwms \
    && useradd --system --gid scwms scwms

COPY --from=build --chown=scwms:scwms /app/target/backend-*.jar app.jar

USER scwms

EXPOSE 8070

ENTRYPOINT ["java", "-jar", "app.jar"]
