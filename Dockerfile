# syntax=docker/dockerfile:1

# bump: srt /SRT_VERSION=([\d.]+)/ https://github.com/Haivision/srt.git|^1
# bump: srt after ./hashupdate Dockerfile SRT $LATEST
# bump: srt link "Release notes" https://github.com/Haivision/srt/releases/tag/v$LATEST
ARG SRT_VERSION=1.5.6
ARG SRT_URL="https://github.com/Haivision/srt/archive/v$SRT_VERSION.tar.gz"
ARG SRT_SHA256=2c4980c2c4cfd142d21b829d939dc51db9c6628af5967fff62fd7290769569c7

# Must be specified
ARG ALPINE_VERSION

FROM alpine:${ALPINE_VERSION} AS base

FROM base AS download
ARG SRT_URL
ARG SRT_SHA256
ARG WGET_OPTS="--retry-on-host-error --retry-on-http-error=429,500,502,503 -nv"
WORKDIR /tmp
RUN \
  apk add --no-cache --virtual download \
    coreutils wget tar && \
  wget $WGET_OPTS -O libsrt.tar.gz "$SRT_URL" && \
  echo "$SRT_SHA256  libsrt.tar.gz" | sha256sum --status -c - && \
  mkdir srt && \
  tar xf libsrt.tar.gz -C srt --strip-components=1 && \
  rm libsrt.tar.gz && \
  apk del download

FROM base AS build
COPY --from=download /tmp/srt/ /tmp/srt/
WORKDIR /tmp/srt/build
RUN \
  apk add --no-cache --virtual build \
    build-base cmake pkgconf \
    openssl-dev openssl-libs-static && \
  cmake \
    -G"Unix Makefiles" \
    -DCMAKE_VERBOSE_MAKEFILE=ON \
    -DCMAKE_BUILD_TYPE=Release \
    -DENABLE_SHARED=OFF \
    -DENABLE_APPS=OFF \
    -DENABLE_CXX11=ON \
    -DUSE_STATIC_LIBSTDCXX=ON \
    -DOPENSSL_USE_STATIC_LIBS=ON \
    -DENABLE_LOGGING=OFF \
    -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_INSTALL_INCLUDEDIR=include \
    -DCMAKE_INSTALL_BINDIR=bin \
    .. && \
  make -j$(nproc) install && \
  pkg-config --exists --modversion --path srt && \
  ar -t /usr/local/lib/libsrt.a && \
  readelf -h /usr/local/lib/libsrt.a && \
  apk del build

FROM scratch
ARG SRT_VERSION
COPY --from=build /usr/local/lib/pkgconfig/srt.pc /usr/local/lib/pkgconfig/srt.pc
COPY --from=build /usr/local/lib/libsrt.a /usr/local/lib/libsrt.a
COPY --from=build /usr/local/include/srt/ /usr/local/include/srt/
