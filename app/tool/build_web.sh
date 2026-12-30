#!/bin/sh
# Builds the web app into build/web, ready to put online.
#   SERVER=https://<project>.supabase.co PUBLIC_KEY=sb_publishable_... sh tool/build_web.sh
# ON_DEVICE=true keeps everything in the browser instead of our server (docs/live-system.md, step 4).
set -eu
cd "$(dirname "$0")/.."

# A typing mistake here could let the page talk to a stranger's server.
name=${SERVER:?Set SERVER to the address of the Supabase project}
name=${name#https://}
name=${name%.supabase.co}
case "$name" in
  '' | *[!a-z0-9]*) echo "SERVER should look like https://<project>.supabase.co, with nothing after it." >&2; exit 1 ;;
esac
SERVER="https://$name.supabase.co"

# Everyone can read what is in the app, so a secret key must never get in.
case "${PUBLIC_KEY:?Set PUBLIC_KEY to the project’s publishable key}" in
  sb_publishable_*) ;;
  *) echo "PUBLIC_KEY has to start with sb_publishable_. Never use a secret key here." >&2; exit 1 ;;
esac

case "${ON_DEVICE:=false}" in
  true | false) ;;
  *) echo "ON_DEVICE has to be true or false." >&2; exit 1 ;;
esac

flutter build web --dart-define="SERVER=$SERVER" --dart-define="PUBLIC_KEY=$PUBLIC_KEY" --dart-define="ON_DEVICE=$ON_DEVICE" --csp --no-web-resources-cdn --web-content-hash

# Only for finding faults in the drawing engine. They are large, and nobody's browser asks for them.
find build/web -name '*.symbols' -delete
sed "s|OUR_SERVER|$SERVER|" web/_headers > build/web/_headers
