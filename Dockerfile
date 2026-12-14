# Stage 1: Compile the UniSphere Flutter Web production bundle using official Flutter stable
FROM debian:bookworm-slim AS flutter-builder

RUN apt-get update && apt-get install -y --no-install-recommends \
    curl git unzip xz-utils ca-certificates \
    && rm -rf /var/lib/apt/lists/*

RUN git clone --depth 1 --branch stable https://github.com/flutter/flutter.git /sdks/flutter
ENV PATH="/sdks/flutter/bin:/sdks/flutter/bin/cache/dart-sdk/bin:${PATH}"
ENV TAR_OPTIONS="--no-same-owner"

RUN flutter config --no-analytics --enable-web && flutter precache --web --no-android --no-ios --no-linux --no-macos --no-windows

WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
RUN flutter build web --release --no-wasm-dry-run

# Stage 2: Lightweight Node.js production server for Render
# Serves Flutter Web + /api/public-config + secured /api/ai-assistant proxy
FROM node:22-alpine AS runner

WORKDIR /app
ENV NODE_ENV=production
ENV PORT=10000

COPY --from=flutter-builder /app/build/web ./build/web
COPY server ./server

EXPOSE 10000
CMD ["node", "server/index.mjs"]
