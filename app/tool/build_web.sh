#!/bin/sh
# Builds the web app into build/web, ready to put online.
#   SERVER=https://<project>.supabase.co sh tool/build_web.sh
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

flutter build web --csp --no-web-resources-cdn --web-content-hash

# Only for finding faults in the drawing engine. They are large, and nobody's browser asks for them.
find build/web -name '*.symbols' -delete
sed "s|OUR_SERVER|$SERVER|" web/_headers > build/web/_headers
