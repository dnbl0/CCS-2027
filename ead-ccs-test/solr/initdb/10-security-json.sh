#!/bin/bash
# Solr's security.json (authentication and authorisation) must be in SOLR_HOME, which the solr:10 image sets to /var/solr/data.
# The image copies it to /opt/solr/server/solr/ (where a host may also mount its own), a place Solr 10 does not read: there the
# core answered without a password. This runs before Solr starts, on every start (the image's docker-entrypoint-initdb.d), and
# puts the file where Solr reads it. If it is missing or unreadable Solr does not start: never a core without a password.
set -euo pipefail

src=/opt/solr/server/solr/security.json
dest="${SOLR_HOME:-/var/solr/data}/security.json"

if [ ! -r "$src" ]; then
  echo "security.json is missing or unreadable at $src: Solr will not start without it" >&2
  exit 1
fi

cp "$src" "$dest"
chmod 600 "$dest"
echo "security.json copied to $dest"
