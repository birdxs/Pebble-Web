# Stage 1: Build React frontend
FROM node:20-alpine AS frontend
WORKDIR /app
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci
COPY frontend/ .
RUN npm run build

# Stage 2: Build Rust backend
FROM rust:1.91-alpine AS backend
# Alpine 3.23.0 ships apk-tools 3.0.1, whose trigger execution (execveat on a
# memfd) breaks under BuildKit's fallback QEMU on emulated platforms.
# Upgrade apk-tools first; see https://github.com/moby/buildkit/issues/6400
RUN apk upgrade --no-cache --scripts=no apk-tools
RUN apk add --no-cache musl-dev pkgconfig openssl-dev openssl-libs-static
WORKDIR /app
COPY Cargo.toml Cargo.lock ./
COPY crates/ crates/
COPY src/ src/
RUN cargo build --release

# Stage 3: Final minimal image
FROM alpine:3.20
RUN apk add --no-cache ca-certificates
COPY --from=backend /app/target/release/pebble-web /usr/local/bin/
COPY --from=frontend /app/dist /usr/local/share/pebble-web/static
EXPOSE 8080
VOLUME /data
ENV PEBBLE_DATA_DIR=/data
ENV PEBBLE_STATIC_DIR=/usr/local/share/pebble-web/static
CMD ["pebble-web"]
