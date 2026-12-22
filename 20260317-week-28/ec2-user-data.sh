#!/bin/bash
set -euxo pipefail

exec > >(tee /var/log/jenkins-bootstrap.log | logger -t jenkins-bootstrap -s 2>/dev/console) 2>&1

JENKINS_PLUGIN_FILE="/usr/local/share/jenkins/plugins-full.yaml"
JENKINS_PLUGIN_DIR="/var/lib/jenkins/plugins"

# Keep the system current
sudo dnf update -y

# Install Jenkins (Amazon Linux 2023 / RPM-family path)
sudo wget -O /etc/yum.repos.d/jenkins.repo https://pkg.jenkins.io/redhat-stable/jenkins.repo
sudo rpm --import https://pkg.jenkins.io/redhat-stable/jenkins.io-2023.key
sudo dnf install -y java-21-amazon-corretto jenkins curl wget

# Do not start Jenkins until plugins are staged
sudo systemctl stop jenkins || true

# Write the shared plugin manifest injected by Terraform.
# In Terraform, render this file with:
# templatefile("${path.module}/ec2-user-data.sh", { plugins_yaml = file("${path.module}/plugins-full-list.yaml") })
sudo mkdir -p /usr/local/share/jenkins
sudo tee "${JENKINS_PLUGIN_FILE}" >/dev/null <<'YAML'
${plugins_yaml}
YAML

# Install the requested plugins and let jenkins-plugin-cli resolve dependencies.
# --latest=false is important when versions are pinned in the manifest.
sudo mkdir -p "${JENKINS_PLUGIN_DIR}"
sudo jenkins-plugin-cli \
  --plugin-file "${JENKINS_PLUGIN_FILE}" \
  --plugin-download-directory "${JENKINS_PLUGIN_DIR}" \
  --latest=false

sudo chown -R jenkins:jenkins /var/lib/jenkins /usr/local/share/jenkins
sudo systemctl enable jenkins
sudo systemctl start jenkins
sudo systemctl status --no-pager jenkins || true

echo "Initial admin password:"
sudo cat /var/lib/jenkins/secrets/initialAdminPassword || true
