FROM --platform=$BUILDPLATFORM node:24-bookworm-slim AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-fund --no-audit
COPY . .
RUN npm run build

FROM nginx:alpine
COPY --from=build /app/dist/ /srv/bookshelf/
COPY infra/docker/nginx.conf /etc/nginx/nginx.conf
COPY infra/docker/start.sh /start.sh
USER nginx
EXPOSE 8080
ENTRYPOINT ["/bin/sh", "/start.sh"]
