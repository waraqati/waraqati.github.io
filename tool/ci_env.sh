#!/usr/bin/env bash
# يحسب رقم النسخة ورابط الموقع من اسم المستودع، فلا يُكتب أي رابط يدوياً.
set -euo pipefail
owner="${GITHUB_REPOSITORY%%/*}"
repo="${GITHUB_REPOSITORY##*/}"
host="$(echo "$owner" | tr '[:upper:]' '[:lower:]').github.io"
if [ "$(echo "$repo" | tr '[:upper:]' '[:lower:]')" = "$host" ]; then
  base="/"
else
  base="/$repo/"
fi
{
  echo "BASE_HREF=$base"
  echo "APP_URL=https://$host$base"
  echo "APP_VERSION=2.0.$GITHUB_RUN_NUMBER"
} >> "$GITHUB_ENV"
