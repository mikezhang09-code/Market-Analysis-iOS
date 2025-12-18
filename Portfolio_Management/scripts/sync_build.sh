#!/bin/bash
# Build the web app (if node is present) and copy the output into the Xcode project's WebContent folder.
# This improved script copies only common web asset file types to avoid bundling large datasets or code files.
set -euo pipefail

REPO_ROOT="${SRCROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
WEB_REPO="/Users/admin/Documents/Portfolio/Market-Indices-Analysis"

# Default output directory within the web repo (not used for static repo)
WEB_DIST_DIR="dist"
XCODE_WEB_CONTENT_DIR="$REPO_ROOT/Portfolio_Management/WebContent"

# Ensure destination exists
mkdir -p "$XCODE_WEB_CONTENT_DIR"

# If package.json exists, try to build; otherwise we'll copy static files from the repo root
if [ -f "$WEB_REPO/package.json" ]; then
  echo "Found package.json in $WEB_REPO"
  cd "$WEB_REPO"

  # Prefer npm ci if lockfile exists
  if [ -f "package-lock.json" ]; then
    echo "Running npm ci"
    npm ci
  elif [ -f "yarn.lock" ]; then
    echo "Running yarn install"
    yarn install --frozen-lockfile
  else
    echo "Running npm install"
    npm install
  fi

  # Determine build script name
  if grep -q "\"build\"" package.json; then
    echo "Running npm run build"
    npm run build
  else
    echo "No build script detected; skipping build step"
  fi
fi

# Determine the source directory to copy from
if [ -d "$WEB_REPO/dist" ]; then
  SRC_DIR="$WEB_REPO/dist"
elif [ -d "$WEB_REPO/build" ]; then
  SRC_DIR="$WEB_REPO/build"
elif [ -d "$WEB_REPO/out" ]; then
  SRC_DIR="$WEB_REPO/out"
else
  SRC_DIR="$WEB_REPO"
fi

# Use rsync with include/exclude rules to only copy web assets
# Include common web file extensions and directories; exclude everything else.
rsync -av --delete \
  --include='*/' \
  --include='*.html' \
  --include='*.htm' \
  --include='*.js' \
  --include='*.mjs' \
  --include='*.css' \
  --include='*.png' \
  --include='*.jpg' \
  --include='*.jpeg' \
  --include='*.svg' \
  --include='*.gif' \
  --include='*.webp' \
  --include='*.json' \
  --include='*.map' \
  --include='*.woff' \
  --include='*.woff2' \
  --include='*.ttf' \
  --include='*.eot' \
  --exclude='*' \
  "$SRC_DIR/" "$XCODE_WEB_CONTENT_DIR/"

echo "Web content synced from $SRC_DIR to $XCODE_WEB_CONTENT_DIR"
