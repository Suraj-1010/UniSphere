# Stage 1: Compile the UniSphere Flutter Web production bundle
FROM ghcr.io/cirruslabs/flutter:stable AS flutter-builder

RUN flutter config --no-analytics && flutter channel stable && flutter upgrade --force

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
