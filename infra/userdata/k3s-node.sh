# ---- common setup of both k3s nodes ----
# kubelet pulls images from ECR with the instance role: no registry password anywhere.
mkdir -p /var/lib/rancher/credentialprovider/bin
curl -fsSL -o /var/lib/rancher/credentialprovider/bin/ecr-credential-provider \
  "https://storage.googleapis.com/k8s-artifacts-prod/binaries/cloud-provider-aws/v1.31.0/linux/amd64/ecr-credential-provider-linux-amd64"
chmod 0755 /var/lib/rancher/credentialprovider/bin/ecr-credential-provider
cat > /var/lib/rancher/credentialprovider/config.yaml <<'CFG'
apiVersion: kubelet.config.k8s.io/v1
kind: CredentialProviderConfig
providers:
  - name: ecr-credential-provider
    matchImages:
      - "*.dkr.ecr.*.amazonaws.com"
    defaultCacheDuration: "6h"
    apiVersion: credentialprovider.kubelet.k8s.io/v1
CFG

TOKEN=$(curl -sX PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
NODE_IP=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/local-ipv4)

get_k3s_token() {
  aws secretsmanager get-secret-value --region "$REGION" --secret-id "$K3S_SECRET_ID" \
    --query SecretString --output text 2>/dev/null
}
