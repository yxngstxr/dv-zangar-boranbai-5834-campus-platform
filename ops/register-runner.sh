#!/usr/bin/env bash
# Install the GitHub Actions runner on the k3s server. It uses the VM's instance role, so
# no cloud keys are stored in GitHub. Get the one-hour token on GitHub:
#   Settings -> Actions -> Runners -> New self-hosted runner  (copy the value after --token)
set -euo pipefail

usage() {
  echo "usage: $0 <registration-token>" >&2
  exit 2
}
[ $# -eq 1 ] || usage
token=$1
cd "$(dirname "$0")/.."

bash ops/ssm-run.sh server "
set -euo pipefail
dnf -y install docker libicu git tar >/dev/null
systemctl enable --now docker
id runner >/dev/null 2>&1 || useradd -m -G docker runner
# the runner calls kubectl through k3s, which needs no extra access: deploys go through SSM
install -d -o runner -g runner /home/runner/actions-runner
cd /home/runner/actions-runner
if [ ! -x ./run.sh ]; then
  rel=\$(curl -fsS https://api.github.com/repos/actions/runner/releases/latest)
  v=\$(echo \"\$rel\" | grep -m1 tag_name | sed 's/.*\"v\\([^\"]*\\)\".*/\\1/')
  curl -fsSL -o runner.tgz https://github.com/actions/runner/releases/download/v\$v/actions-runner-linux-x64-\$v.tar.gz
  tar xzf runner.tgz && rm runner.tgz && chown -R runner:runner .
fi
runuser -u runner -- ./config.sh --unattended --replace --name dv-server --labels lab-server \
  --url https://github.com/yxngstxr/dv-zangar-boranbai-5834-campus-platform --token $token
./svc.sh install runner
./svc.sh start
./svc.sh status | head -5
"
