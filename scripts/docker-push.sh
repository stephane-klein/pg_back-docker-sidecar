#!/usr/bin/env bash
set -e

cd "$(dirname "$0")/../"

docker push ghcr.io/gibbon-lab/pg_back-docker-sidecar:latest
