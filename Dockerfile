# syntax=docker/dockerfile:1
FROM python:3.12-slim AS downloader

RUN apt-get update \
    && apt-get install -y --no-install-recommends ffmpeg ca-certificates \
    && pip install --no-cache-dir -U yt-dlp \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /downloads
COPY links.txt /downloads/links.txt

RUN --mount=type=secret,id=yt_cookies \
    set -eu; \
    mkdir -p /out/videos; \
    COOKIE_TMP="$(mktemp)"; \
    trap 'rm -f "$COOKIE_TMP"' EXIT; \
    cp /run/secrets/yt_cookies "$COOKIE_TMP"; \
    while IFS= read -r url || [ -n "$url" ]; do \
      url="$(echo "$url" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"; \
      [ -z "$url" ] && continue; \
      case "$url" in \#*) continue ;; esac; \
      yt-dlp \
        --cookies "$COOKIE_TMP" \
        --no-playlist \
        --no-abort-on-error \
        --remote-components ejs:github \
        -f "bv*[vcodec^=avc1][ext=mp4]+ba[acodec^=mp4a]/b[ext=mp4]/bv*+ba/b" \
        --merge-output-format mp4 \
        -o "/out/videos/%(id)s.%(ext)s" \
        "$url" || echo "WARN: failed $url"; \
    done < /downloads/links.txt

FROM nginx:alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY index.html /usr/share/nginx/html/index.html
COPY --from=downloader /out/videos/ /usr/share/nginx/html/videos/

EXPOSE 80
