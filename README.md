# Linux Auto-Update Script

[![Pipeline](https://github.com/chrispivonka/linux-auto-update-script/actions/workflows/pipeline.yml/badge.svg?branch=main)](https://github.com/chrispivonka/linux-auto-update-script/actions/workflows/pipeline.yml)
[![Release](https://img.shields.io/github/v/release/chrispivonka/linux-auto-update-script?sort=semver)](https://github.com/chrispivonka/linux-auto-update-script/releases/latest)
[![Last commit](https://img.shields.io/github/last-commit/chrispivonka/linux-auto-update-script/main)](https://github.com/chrispivonka/linux-auto-update-script/commits/main)
[![Open PRs](https://img.shields.io/github/issues-pr/chrispivonka/linux-auto-update-script)](https://github.com/chrispivonka/linux-auto-update-script/pulls)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

[![Bash](https://img.shields.io/badge/shell-bash-4eaa25?logo=gnubash&logoColor=white)](update_script.sh)
[![Platform: Linux](https://img.shields.io/badge/platform-Ubuntu%20%2F%20Debian-e95420?logo=ubuntu&logoColor=white)](Dockerfile)
[![Homebrew](https://img.shields.io/badge/also%20updates-Homebrew-fbb040?logo=homebrew&logoColor=black)](update_script.sh)
[![Dependabot](https://img.shields.io/badge/dependabot-enabled-025e8c?logo=dependabot)](.github/dependabot.yml)
[![Conventional Commits](https://img.shields.io/badge/Conventional%20Commits-1.0.0-fe5196?logo=conventionalcommits&logoColor=white)](https://www.conventionalcommits.org)

A reliable, automated system to keep Ubuntu/Debian packages and Homebrew apps up to date. This script handles the entire lifecycle of an update, including automated reboots and post-reboot verification cycles.

| Output | What it is | Where |
| --- | --- | --- |
| `update_script.sh`, `bootstrap_updates.sh` | The two scripts, attached to every release | [Latest release](https://github.com/chrispivonka/linux-auto-update-script/releases/latest) |

## Contents

- [Features](#features)
- [Architecture](#architecture)
- [Repository layout](#repository-layout)
- [Getting started](#getting-started)
- [Logs](#logs)
- [Testing](#testing)
- [CI/CD and releases](#cicd-and-releases)
- [Contributing](#contributing)

## Features

*   **Unified Updates**: Runs `apt update/upgrade` and `brew update/upgrade` in one pass.
*   **Intelligent Reboot Cycle**: Detects if a reboot is required, restarts the system, and verifies updates again upon booting.
*   **Infinite Loop Protection**: Safeguard built-in to prevent more than 5 consecutive reboots.
*   **Clean Logging**: Daily log rotation stored in `~/SystemUpdates` with automatic cleanup of logs older than 30 days.
*   **Docker Testable**: Includes a Dockerfile to simulate and test the update/reboot logic safely.

## Architecture

```mermaid
flowchart LR
  cron[[root crontab]] -- 04:00 daily --> update[update_script.sh<br/>apt + brew]
  update -- reboot required --> reboot((reboot))
  reboot -- "@reboot" --> boot[bootstrap_updates.sh]
  boot --> update
  update --> logs[(~/SystemUpdates logs)]
```

`update_script.sh` runs the updates and checks whether a reboot is needed; `bootstrap_updates.sh`
runs at boot and resumes a pending cycle. A counter stops the cycle after 5 consecutive reboots.

## Repository layout

```
update_script.sh       The update engine: apt and brew, reboot detection, logging
bootstrap_updates.sh   Runs at boot and resumes a pending update cycle
update_script_v1.sh    An earlier version of update_script.sh
Dockerfile             Ubuntu 26.10 test environment
tests/container-test.sh   Builds the image and runs a full update cycle (CI's custom check)
```

## Getting started

### Prerequisites

| Tool | Version | Pinned in |
| --- | --- | --- |
| Ubuntu or Debian with `apt` | | the target machine |
| [Homebrew](https://brew.sh) | optional | updated too when present (`BREW_PATH`) |
| [Docker](https://www.docker.com) | any recent | only for testing |

### 1. Permissions
Ensure both scripts are executable:
```bash
chmod +x ~/GitHub/linux-auto-update-script/*.sh
```

### 2. Configure Automation (Crontab)
To enable the daily check and the boot-time resumption, you must add the scripts to your system's root crontab. This allows apt to run without manual password entry. Cron runs with a minimal environment, so use absolute paths.

  1. Open the crontab editor:
  ```bash
  sudo crontab -e
  ```
  2. Add these two lines to the bottom (replace the repo path with yours):
  ```bash
    # 1. Resume update cycle on system boot if a reboot was just performed
    @reboot /bin/bash /home/youruser/GitHub/linux-auto-update-script/bootstrap_updates.sh

    # 2. Start the primary daily update check at 4:00 AM
    0 4 * * * /bin/bash /home/youruser/GitHub/linux-auto-update-script/update_script.sh
  ```
  3. Optional overrides for non-standard setups:
  ```bash
    # Custom log location
    LOG_DIR=/var/log/SystemUpdates

    # Custom Homebrew path
    BREW_PATH=/home/linuxbrew/.linuxbrew/bin/brew
  ```



## Logs

All activity is recorded in your home directory for easy auditing:
  - Daily Logs: ~/SystemUpdates/unified_updates_YYYY-MM-DD.log
  - Reboot Records: If a reboot is triggered, the specific packages responsible are saved to `~/SystemUpdates/reboot_trigger_HH-MM.txt`.
  - The script automatically purges log files older than 30 days to save disk space.

## Testing

You can verify the logic—including the reboot flag handoff—using Docker. Since containers cannot "reboot" hardware, we use a Docker Restart Policy to simulate the cycle.
  1. Build the image:
  ```bash
  docker build -t auto-updater .
  ```
  2. Run the test container:
  ```bash
    docker run -it --name update-test \
    --restart always \
    -v $(pwd):/home/testuser/GitHub/linux-auto-update-script \
    auto-updater
  ```
  3. Simulate a Reboot Requirement:
    a. While the container is running, open a separate terminal and run:
    ```bash
    docker exec -u root update-test touch /var/run/reboot-required
    ```
The container will detect the file, exit (simulating a reboot), and Docker will instantly restart it, triggering bootstrap_updates.sh to resume the cycle.

CI runs `tests/container-test.sh`, which builds the image and checks that an update cycle starts and
completes.

## CI/CD and releases

CI and releases come from the shared
[`chrispivonka/github-actions`](https://github.com/chrispivonka/github-actions) pipeline
(`.github/workflows/pipeline.yml`), which detects the languages in the repo and runs the matching
checks.

| Event | What happens |
| --- | --- |
| Pull request | PR title check, secret and vulnerability scans, workflow lint, shellcheck, hadolint, then `tests/container-test.sh` |
| Merge to `main` | CI, then a release for `feat`, `fix`, `perf`, `refactor`, `revert` or breaking changes, with `update_script.sh` and `bootstrap_updates.sh` attached |

- PR titles must follow [Conventional Commits](https://www.conventionalcommits.org); the title
  decides whether a merge releases.
- Dependabot opens weekly updates for the Docker base image and GitHub Actions. Updates, majors
  included, merge themselves once the pipeline passes (`merge-when-green.yml`).

## Contributing

Issues and pull requests are welcome. Branch from `main`, keep pull request titles in Conventional
Commit form, and make sure `tests/container-test.sh` passes.
