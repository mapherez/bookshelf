#!/bin/sh
set -eu
client=${GOOGLE_DRIVE_CLIENT_ID:-}
case "$client" in
  *[!A-Za-z0-9._-]*)
    echo "Invalid GOOGLE_DRIVE_CLIENT_ID" >&2
    exit 1
    ;;
esac
printf 'window.bookshelfClientId = "%s";\n' "$client" > /tmp/runtime-config.js
exec nginx -g 'daemon off;'
