#!/bin/bash

set -e

NAMESPACE="${NAMESPACE:-appcat-e2e}"
NAME="${1:-redis-e2e-test}"
EXPECTED="${2:-3}"
TIMEOUT="${3:-900}"

echo "=== Checking that StatefulSet redis-node has exactly $EXPECTED ready replicas ==="

ns=$(kubectl -n "$NAMESPACE" get vshnredis.vshn.appcat.vshn.io "$NAME" -oyaml | yq -r '.status.instanceNamespace')

DEADLINE=$(($(date +%s) + TIMEOUT))
while true; do
  DESIRED=$(kubectl -n "$ns" get statefulset redis-node -o jsonpath='{.spec.replicas}' 2>/dev/null || true)
  CURRENT=$(kubectl -n "$ns" get statefulset redis-node -o jsonpath='{.status.replicas}' 2>/dev/null || true)
  READY=$(kubectl -n "$ns" get statefulset redis-node -o jsonpath='{.status.readyReplicas}' 2>/dev/null || true)

  HOST=$(kubectl -n "$NAMESPACE" get secret "${NAME}-creds" -o go-template='{{index .data "REDIS_HOST" | base64decode}}' 2>/dev/null || true)

  if [ "${DESIRED:-0}" -eq "$EXPECTED" ] && [ "${CURRENT:-0}" -eq "$EXPECTED" ] && [ "${READY:-0}" -eq "$EXPECTED" ]; then
    case "$HOST" in
      redis-master.*)
        echo "SUCCESS: StatefulSet redis-node has $READY/$DESIRED ready replicas in $ns"
        echo "SUCCESS: Connection host is $HOST"
        exit 0
        ;;
    esac
    echo "StatefulSet redis-node has $READY/$DESIRED ready replicas, connection host is '$HOST'"
  else
    echo "StatefulSet redis-node has ${READY:-0}/${CURRENT:-0} ready replicas (desired: ${DESIRED:-0}, expected exactly $EXPECTED) in $ns"
  fi

  if [ $(date +%s) -gt $DEADLINE ]; then
    echo "ERROR: Timeout waiting for StatefulSet redis-node with exactly $EXPECTED ready replicas"
    kubectl -n "$ns" describe statefulset redis-node
    exit 1
  fi

  sleep 5
done
