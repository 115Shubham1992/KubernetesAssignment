# syntax=docker/dockerfile:1.6
# -----------------------------------------------------------------------------
# Stage 1: build the Spring Boot fat jar with Gradle
# -----------------------------------------------------------------------------
FROM eclipse-temurin:17-jdk AS builder
WORKDIR /workspace

# Copy only what's needed for the Gradle build (better layer caching)
COPY gradlew settings.gradle build.gradle ./
COPY gradle ./gradle
COPY src ./src

RUN chmod +x gradlew \
 && ./gradlew --no-daemon clean bootJar -x test

# -----------------------------------------------------------------------------
# Stage 2: minimal runtime image
# -----------------------------------------------------------------------------
FROM eclipse-temurin:17-jre
WORKDIR /app

# Run as non-root user (security best practice)
RUN groupadd --system spring && useradd --system --gid spring spring
USER spring:spring

COPY --from=builder /workspace/build/libs/*.jar /app/app.jar

EXPOSE 8080

# JVM tuned for containers; overridable via env var JAVA_OPTS
ENV JAVA_OPTS="-XX:+UseContainerSupport -XX:MaxRAMPercentage=75.0"

ENTRYPOINT ["sh", "-c", "exec java $JAVA_OPTS -jar /app/app.jar"]
