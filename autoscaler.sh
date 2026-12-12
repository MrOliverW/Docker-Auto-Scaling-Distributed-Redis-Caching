#!/usr/bin/env bash
set -euo pipefail

SERVICE="web"
MIN_REPLICAS=2
MAX_REPLICAS=6
SCALE_UP_CPU=50.0     # Scale up if avg CPU > 50%
SCALE_DOWN_CPU=20.0   # Scale down if avg CPU < 20%
COOLDOWN=20           # Seconds to wait after scaling (prevents flapping)
LAST_SCALE_TIME=0

echo "Starting Docker Compose Autoscaler for service '$SERVICE' (Min: $MIN_REPLICAS, Max: $MAX_REPLICAS)..."

while true; do
  CURRENT_TIME=$(date +%s)
  CONTAINER_IDS=$(docker compose ps -q "$SERVICE")
  CURRENT_REPLICAS=$(echo "$CONTAINER_IDS" | wc -w | tr -d ' ')

  if [ "$CURRENT_REPLICAS" -eq 0 ]; then
    echo "No running containers found for $SERVICE. Waiting..."
    sleep 5
    continue
  fi

  # Calculate average CPU % across all active web replicas
  AVG_CPU=$(docker stats --no-stream --format "{{.CPUPerc}}" $CONTAINER_IDS \
    | sed 's/%//g' \
    | awk '{sum+=$1; count++} END {if (count>0) printf "%.2f", sum/count; else print "0"}')

  TIME_SINCE_SCALE=$((CURRENT_TIME - LAST_SCALE_TIME))
  echo "[$(date +%H:%M:%S)] Replicas: $CURRENT_REPLICAS | Avg CPU: ${AVG_CPU}% | Cooldown remaining: $(( COOLDOWN > TIME_SINCE_SCALE ? COOLDOWN - TIME_SINCE_SCALE : 0 ))s"

  if [ "$TIME_SINCE_SCALE" -ge "$COOLDOWN" ]; then
    # Scale Up Check
    if (( $(echo "$AVG_CPU > $SCALE_UP_CPU" | bc -l) )) && [ "$CURRENT_REPLICAS" -lt "$MAX_REPLICAS" ]; then
      NEW_REPLICAS=$((CURRENT_REPLICAS + 1))
      echo ">>> HIGH LOAD (${AVG_CPU}% > ${SCALE_UP_CPU}%). Scaling UP to $NEW_REPLICAS replicas..."
      docker compose up -d --scale "$SERVICE=$NEW_REPLICAS" --no-recreate
      LAST_SCALE_TIME=$(date +%s)

    # Scale Down Check
    elif (( $(echo "$AVG_CPU < $SCALE_DOWN_CPU" | bc -l) )) && [ "$CURRENT_REPLICAS" -gt "$MIN_REPLICAS" ]; then
      NEW_REPLICAS=$((CURRENT_REPLICAS - 1))
      echo ">>> LOW LOAD (${AVG_CPU}% < ${SCALE_DOWN_CPU}%). Scaling DOWN to $NEW_REPLICAS replicas..."
      docker compose up -d --scale "$SERVICE=$NEW_REPLICAS" --no-recreate
      LAST_SCALE_TIME=$(date +%s)
    fi
  fi

  sleep 5
done