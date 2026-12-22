FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /build
COPY pom.xml .
RUN mvn -B -DskipTests dependency:go-offline
COPY src ./src
RUN mvn -B -DskipTests package

FROM eclipse-temurin:21-jre
RUN groupadd --system scwms && useradd --system --gid scwms --home-dir /app scwms
WORKDIR /app
COPY --from=build /build/target/backend-1.0.0-SNAPSHOT.jar /app/app.jar
USER scwms
EXPOSE 8070
ENTRYPOINT ["java","-jar","/app/app.jar"]
