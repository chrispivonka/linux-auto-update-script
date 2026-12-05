#!/usr/bin/env bash
# Container test, run by the shared pipeline (custom-checks): builds the image, starts it with a
# pending reboot marker, and checks that one update cycle starts and finishes without looping.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
root=$PWD

docker build -t linux-auto-updater:test .
mkdir -p "$root/SystemUpdates"
chmod -R a+rwX "$root/SystemUpdates"
touch "$root/SystemUpdates/reboot_in_progress"
docker rm -f test-container >/dev/null 2>&1 || true
docker run -d --name test-container \
  -v "$root:/home/testuser/GitHub/linux-auto-update-script" \
  -v "$root/SystemUpdates:/home/testuser/SystemUpdates" \
  -e LOG_DIR=/home/testuser/SystemUpdates \
  -e HOME=/home/testuser \
  linux-auto-updater:test
trap 'docker stop test-container >/dev/null 2>&1 || true' EXIT

for _ in $(seq 1 90); do
  docker logs test-container 2>&1 | grep -q "Update Cycle Finished" && break
  sleep 1
done
log=$(docker logs test-container 2>&1)

grep -q "Update Cycle Started" <<<"$log" || { echo "✗ Update cycle did not start"; echo "$log"; exit 1; }
echo "✓ Update cycle started"
grep -q "Update Cycle Finished" <<<"$log" || { echo "✗ Update cycle did not complete"; echo "$log"; exit 1; }
echo "✓ Update cycle completed"
cycles=$(grep -c "Update Cycle Started" <<<"$log" || true)
if ((cycles > 2)); then echo "✗ Reboot loop: $cycles cycles"; echo "$log"; exit 1; fi
echo "✓ Container test passed with $cycles update cycle(s)"
