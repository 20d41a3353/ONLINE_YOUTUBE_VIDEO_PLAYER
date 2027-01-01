FROM nginx:alpine

LABEL maintainer="Offline Video Player"
LABEL description="Docker based offline video streaming platform"

COPY index.html /usr/share/nginx/html/index.html

COPY videos/ /usr/share/nginx/html/videos/

RUN nginx -t

EXPOSE 80

HEALTHCHECK --interval=10s \
            --timeout=5s \
            --start-period=10s \
            --retries=5 \
    CMD wget -q -O /dev/null http://127.0.0.1/ || exit 1

CMD ["nginx", "-g", "daemon off;"]
