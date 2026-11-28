#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# Smoke-test the built API image against the Firebase emulators: a write, a
# read back, and a schema route, so a base image that breaks the Firestore
# client or a route-time import fails here rather than after deploy. Run it
# under `firebase emulators:exec --only auth,firestore`, which exports the
# emulator hosts and project this script hands to the container.

set -euo pipefail
set -x

: "${FIRESTORE_EMULATOR_HOST:?run under firebase emulators:exec}"
: "${FIREBASE_AUTH_EMULATOR_HOST:?run under firebase emulators:exec}"
: "${GCLOUD_PROJECT:?run under firebase emulators:exec}"

CONTAINER_NAME="${CONTAINER_NAME:-api-smoke}"
IMAGE_TAG="${IMAGE_TAG:-api-smoke:test}"
PORT="${PORT:-8080}"
FRONTEND_ORIGIN="${FRONTEND_ORIGIN:-http://localhost:5173}"
HEALTH_TIMEOUT_SECONDS="${HEALTH_TIMEOUT_SECONDS:-15}"
REQUEST_TIMEOUT_SECONDS="${REQUEST_TIMEOUT_SECONDS:-10}"

API="http://localhost:$PORT"

# Host networking lets the container reach the emulators on the runner's
# loopback, where they listen.
docker run -d --name "$CONTAINER_NAME" \
  --network host \
  -e PORT="$PORT" \
  -e FRONTEND_ORIGIN="$FRONTEND_ORIGIN" \
  -e FIRESTORE_EMULATOR_HOST="$FIRESTORE_EMULATOR_HOST" \
  -e FIREBASE_AUTH_EMULATOR_HOST="$FIREBASE_AUTH_EMULATOR_HOST" \
  -e GOOGLE_CLOUD_PROJECT="$GCLOUD_PROJECT" \
  "$IMAGE_TAG"

for i in $(seq 1 "$HEALTH_TIMEOUT_SECONDS"); do
  if curl -fsSL "$API/health" >/dev/null 2>&1; then
    echo "Health check passed on attempt $i"
    break
  fi
  if [ "$i" -eq "$HEALTH_TIMEOUT_SECONDS" ]; then
    echo "Container failed to respond after $HEALTH_TIMEOUT_SECONDS seconds"
    docker logs "$CONTAINER_NAME"
    exit 1
  fi
  sleep 1
done

curl -fsSL "$API/health" | jq -e '.status == "ok"'

# The Auth emulator accepts any API key and signs up an anonymous user.
token=$(
  curl -fsSL --max-time "$REQUEST_TIMEOUT_SECONDS" -X POST \
    -H 'Content-Type: application/json' \
    -d '{"returnSecureToken":true}' \
    "http://$FIREBASE_AUTH_EMULATOR_HOST/identitytoolkit.googleapis.com/v1/accounts:signUp?key=smoke-test" |
    jq -er '.idToken'
)

auth_header="Authorization: Bearer $token"

curl -fsSL --max-time "$REQUEST_TIMEOUT_SECONDS" -X PUT \
  -H "$auth_header" \
  -H 'Content-Type: application/json' \
  -d '{"constellationLevel":2}' \
  "$API/characters/albedo" >/dev/null

curl -fsSL --max-time "$REQUEST_TIMEOUT_SECONDS" \
  -H "$auth_header" \
  "$API/characters/albedo" |
  jq -e '.collection.items[0].data[] | select(.name == "constellationLevel") | .value == 2'

curl -fsSL --max-time "$REQUEST_TIMEOUT_SECONDS" \
  "$API/profiles/json-schema/characters/put-request-v1.json" |
  jq -e '.properties.constellationLevel.type == "integer"'
