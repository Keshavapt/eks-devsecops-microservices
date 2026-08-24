# ---------- Stage 1: Build ----------
# Maven + JDK 17 container compiles the app; nothing needed on the host
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /build

# Copy pom first & download deps -> cached layer unless dependencies change
COPY pom.xml .
RUN mvn -B dependency:go-offline

# Copy source and package (tests run in the CI stage, not here)
COPY src ./src
RUN mvn -B clean package -DskipTests

# ---------- Stage 2: Runtime ----------
# Multi-arch JRE image: runs on Apple Silicon (local) AND amd64 (EC2 CI runner)
FROM eclipse-temurin:17-jre
WORKDIR /app

# Grab whatever jar Stage-1 produced, rename to a stable 'app.jar'
COPY --from=build /build/target/*.jar app.jar

EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
