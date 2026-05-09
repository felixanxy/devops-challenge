#!/bin/bash
set -euo pipefail
exec > >(tee /var/log/userdata.log | logger -t userdata -s 2>/dev/console) 2>&1

echo "=========================================="
echo " Bootstrap started: $(date)"
echo " Project : ${project_name}"
echo " Environment: ${environment}"
echo "=========================================="

####################################
# System update & base dependencies
####################################
apt-get update -y
apt-get upgrade -y
apt-get install -y \
  curl \
  wget \
  git \
  unzip \
  jq \
  apt-transport-https \
  ca-certificates \
  gnupg \
  lsb-release \
  software-properties-common \
  awscli

####################################
# Docker
####################################
echo "--- Installing Docker ---"
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] \
  https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" \
  > /etc/apt/sources.list.d/docker.list
apt-get update -y
apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

systemctl enable docker
systemctl start docker

# Allow jenkins user to run docker (added after jenkins install below)
echo "--- Docker installed ---"

####################################
# k3s
####################################
echo "--- Installing k3s ---"
curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="--write-kubeconfig-mode 644" sh -
systemctl enable k3s
systemctl start k3s

# Wait for k3s to be ready
echo "--- Waiting for k3s to be ready ---"
until kubectl get nodes 2>/dev/null | grep -q "Ready"; do
  echo "k3s not ready yet, waiting 5s..."
  sleep 5
done
echo "--- k3s is ready ---"

# Export kubeconfig globally
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
echo "export KUBECONFIG=/etc/rancher/k3s/k3s.yaml" >> /etc/environment
echo "export KUBECONFIG=/etc/rancher/k3s/k3s.yaml" >> /root/.bashrc

####################################
# Java (required for Jenkins)
####################################
echo "--- Installing Java 21 ---"
apt-get update -y
apt-get install -y fontconfig openjdk-21-jre
echo "--- Java 21 installed ---"

####################################
# Jenkins
####################################
echo "--- Installing Jenkins ---"
mkdir -p /etc/apt/keyrings
wget -O /etc/apt/keyrings/jenkins-keyring.asc \
  https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key
echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc]" \
  https://pkg.jenkins.io/debian-stable binary/ | tee \
  /etc/apt/sources.list.d/jenkins.list > /dev/null
apt-get update -y
apt-get install -y jenkins

# Add jenkins user to docker and sudo groups
usermod -aG docker jenkins
usermod -aG sudo jenkins

# Give jenkins access to kubeconfig
mkdir -p /var/lib/jenkins/.kube
cp /etc/rancher/k3s/k3s.yaml /var/lib/jenkins/.kube/config
chown -R jenkins:jenkins /var/lib/jenkins/.kube
chmod 600 /var/lib/jenkins/.kube/config

# Skip Jenkins setup wizard
mkdir -p /var/lib/jenkins
echo 2.0 > /var/lib/jenkins/jenkins.install.InstallUtil.lastExecVersion
echo 2.0 > /var/lib/jenkins/jenkins.install.UpgradeWizard.state

####################################
# Jenkins Plugins
####################################
echo "--- Installing Jenkins plugins ---"
JENKINS_HOME=/var/lib/jenkins

# Download plugin installation tool
curl -fsSL https://github.com/jenkinsci/plugin-installation-manager-tool/releases/download/2.12.13/jenkins-plugin-manager-2.12.13.jar \
  -o /opt/jenkins-plugin-manager.jar

# Install required plugins
java -jar /opt/jenkins-plugin-manager.jar \
  --war /usr/share/java/jenkins.war \
  --plugin-download-directory $JENKINS_HOME/plugins \
  --plugins \
    git:latest \
    workflow-aggregator:latest \
    pipeline-stage-view:latest \
    docker-workflow:latest \
    docker-plugin:latest \
    kubernetes-cli:latest \
    credentials-binding:latest \
    configuration-as-code:latest \
    job-dsl:latest \
    blueocean:latest \
    github:latest \
    timestamper:latest \
    ws-cleanup:latest \
    ansicolor:latest

chown -R jenkins:jenkins $JENKINS_HOME/plugins

####################################
# Jenkins Configuration as Code (JCasC)
####################################
echo "--- Writing JCasC configuration ---"
mkdir -p /var/lib/jenkins/casc_configs

cat > /var/lib/jenkins/casc_configs/jenkins.yaml << JCASC
jenkins:
  systemMessage: "DevOps Challenge — ${project_name} [${environment}] — Auto Configured via JCasC"
  numExecutors: 2
  scmCheckoutRetryCount: 2

  securityRealm:
    local:
      allowsSignup: false
      users:
        - id: "${jenkins_admin_user}"
          password: "${jenkins_admin_password}"

  authorizationStrategy:
    loggedInUsersCanDoAnything:
      allowAnonymousRead: false

credentials:
  system:
    domainCredentials:
      - credentials:
          - usernamePassword:
              id: "dockerhub-credentials"
              description: "DockerHub username and access token"
              username: "${dockerhub_username}"
              password: "${dockerhub_token}"
              scope: GLOBAL
          - usernamePassword:
              id: "github-credentials"
              description: "GitHub personal access token"
              username: "git"
              password: "${github_token}"
              scope: GLOBAL

unclassified:
  location:
    url: "http://localhost:8080/"

jobs:
  - script: |
      pipelineJob('${project_name}-pipeline') {
        description('CI/CD pipeline for ${project_name} — ${environment}')
        keepDependencies(false)
        definition {
          cpsScm {
            lightweight(true)
            scm {
              git {
                remote {
                  url('${github_repo_url}')
                  credentials('github-credentials')
                }
                branches('*/main')
                extensions {
                  cleanBeforeCheckout()
                }
              }
            }
            scriptPath('jenkins/Jenkinsfile')
          }
        }
        triggers {
          scm('H/2 * * * *')
        }
        disabled(false)
      }
JCASC

# Configure Jenkins to use JCasC via systemd override
mkdir -p /etc/systemd/system/jenkins.service.d
cat > /etc/systemd/system/jenkins.service.d/override.conf << EOF
[Service]
Environment="JAVA_OPTS=-Djenkins.install.runSetupWizard=false -Dcasc.jenkins.config=/var/lib/jenkins/casc_configs"
EOF
systemctl daemon-reload

chown -R jenkins:jenkins /var/lib/jenkins/casc_configs

####################################
# Start Jenkins
####################################
systemctl enable jenkins
systemctl start jenkins

echo "--- Waiting for Jenkins to start ---"
until curl -s http://localhost:8080/login > /dev/null; do
  echo "Jenkins not ready yet, waiting 5s..."
  sleep 5
done
echo "--- Jenkins is ready ---"

####################################
# CloudWatch Agent
####################################
echo "--- Installing CloudWatch Agent ---"
wget -q https://s3.amazonaws.com/amazoncloudwatch-agent/ubuntu/amd64/latest/amazon-cloudwatch-agent.deb \
  -O /tmp/amazon-cloudwatch-agent.deb
dpkg -i /tmp/amazon-cloudwatch-agent.deb

cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json << EOF
{
  "agent": {
    "metrics_collection_interval": 60,
    "run_as_user": "root",
    "logfile": "/opt/aws/amazon-cloudwatch-agent/logs/amazon-cloudwatch-agent.log"
  },
  "metrics": {
    "append_dimensions": {
      "InstanceId": "$${aws:InstanceId}",
      "Environment": "${environment}",
      "Project": "${project_name}"
    },
    "metrics_collected": {
      "cpu": {
        "measurement": ["cpu_usage_idle", "cpu_usage_user", "cpu_usage_system"],
        "metrics_collection_interval": 60,
        "totalcpu": true
      },
      "mem": {
        "measurement": ["mem_used_percent", "mem_available", "mem_total"],
        "metrics_collection_interval": 60
      },
      "disk": {
        "measurement": ["used_percent", "inodes_free"],
        "metrics_collection_interval": 60,
        "resources": ["/"]
      },
      "netstat": {
        "measurement": ["tcp_established", "tcp_time_wait"],
        "metrics_collection_interval": 60
      }
    }
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/syslog",
            "log_group_name": "/${project_name}/${environment}/syslog",
            "log_stream_name": "{instance_id}",
            "timezone": "UTC"
          },
          {
            "file_path": "/var/log/userdata.log",
            "log_group_name": "/${project_name}/${environment}/userdata",
            "log_stream_name": "{instance_id}",
            "timezone": "UTC"
          },
          {
            "file_path": "/var/log/jenkins/jenkins.log",
            "log_group_name": "/${project_name}/${environment}/jenkins",
            "log_stream_name": "{instance_id}",
            "timezone": "UTC"
          }
        ]
      }
    }
  }
}
EOF

/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -s \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

systemctl enable amazon-cloudwatch-agent
systemctl start amazon-cloudwatch-agent
echo "--- CloudWatch Agent started ---"

####################################
# Prometheus (deployed into k3s)
####################################
echo "--- Deploying Prometheus into k3s ---"

export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# Namespace
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -

# Prometheus ConfigMap
cat > /tmp/prometheus-config.yaml << 'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: prometheus-config
  namespace: monitoring
data:
  prometheus.yml: |
    global:
      scrape_interval: 15s
      evaluation_interval: 15s

    scrape_configs:
      - job_name: 'prometheus'
        static_configs:
          - targets: ['localhost:9090']

      - job_name: '${app_name}'
        static_configs:
          - targets: ['${app_name}-service.default.svc.cluster.local:80']
        metrics_path: '/metrics'

      - job_name: 'k3s-nodes'
        static_configs:
          - targets: ['localhost:10250']
        scheme: https
        tls_config:
          insecure_skip_verify: true
EOF
kubectl apply -f /tmp/prometheus-config.yaml

# Prometheus Deployment
cat > /tmp/prometheus-deployment.yaml << 'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: prometheus
  namespace: monitoring
  labels:
    app: prometheus
spec:
  replicas: 1
  selector:
    matchLabels:
      app: prometheus
  template:
    metadata:
      labels:
        app: prometheus
    spec:
      containers:
        - name: prometheus
          image: prom/prometheus:latest
          args:
            - "--config.file=/etc/prometheus/prometheus.yml"
            - "--storage.tsdb.path=/prometheus"
            - "--web.console.libraries=/usr/share/prometheus/console_libraries"
            - "--web.console.templates=/usr/share/prometheus/consoles"
          ports:
            - containerPort: 9090
          volumeMounts:
            - name: prometheus-config
              mountPath: /etc/prometheus
            - name: prometheus-storage
              mountPath: /prometheus
      volumes:
        - name: prometheus-config
          configMap:
            name: prometheus-config
        - name: prometheus-storage
          emptyDir: {}
EOF
kubectl apply -f /tmp/prometheus-deployment.yaml

# Prometheus Service (NodePort so it's accessible from outside)
cat > /tmp/prometheus-service.yaml << 'EOF'
apiVersion: v1
kind: Service
metadata:
  name: prometheus-service
  namespace: monitoring
spec:
  type: NodePort
  selector:
    app: prometheus
  ports:
    - protocol: TCP
      port: 9090
      targetPort: 9090
      nodePort: 30090
EOF
kubectl apply -f /tmp/prometheus-service.yaml

####################################
# Grafana (deployed into k3s)
####################################
echo "--- Deploying Grafana into k3s ---"

cat > /tmp/grafana-deployment.yaml << 'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: grafana
  namespace: monitoring
  labels:
    app: grafana
spec:
  replicas: 1
  selector:
    matchLabels:
      app: grafana
  template:
    metadata:
      labels:
        app: grafana
    spec:
      containers:
        - name: grafana
          image: grafana/grafana:latest
          ports:
            - containerPort: 3000
          env:
            - name: GF_SECURITY_ADMIN_PASSWORD
              value: "admin"
            - name: GF_USERS_ALLOW_SIGN_UP
              value: "false"
          volumeMounts:
            - name: grafana-storage
              mountPath: /var/lib/grafana
      volumes:
        - name: grafana-storage
          emptyDir: {}
EOF
kubectl apply -f /tmp/grafana-deployment.yaml

cat > /tmp/grafana-service.yaml << 'EOF'
apiVersion: v1
kind: Service
metadata:
  name: grafana-service
  namespace: monitoring
spec:
  type: NodePort
  selector:
    app: grafana
  ports:
    - protocol: TCP
      port: 3000
      targetPort: 3000
      nodePort: 30030
EOF
kubectl apply -f /tmp/grafana-service.yaml

echo "--- Prometheus and Grafana deployed ---"

####################################
# Done
####################################
echo "=========================================="
echo " Bootstrap complete: $(date)"
echo " Jenkins  : http://$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4):8080"
echo " Prometheus: http://$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4):30090"
echo " Grafana  : http://$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4):30030"
echo "=========================================="
