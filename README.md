# DevSecOps CI/CD Pipeline (Blue-Green on EC2)

Built a CI/CD pipeline for a Node.js 22 / Express service that runs security checks before deploying, provisions the AWS EC2 host with Terraform, and rolls out updates across two container slots (`blue` and `green`) so `/health` stays up.

## How the pipeline runs

When a commit lands on `main`, GitHub Actions runs `build-and-verify` first and only moves to `deploy` if all checks pass:

1. Boots the Express app locally in CI and checks `/health`.
2. Runs static analysis (SonarQube) and dependency checks (Snyk).
3. Builds the Docker image from `node:22-alpine`.
4. Scans the image with Trivy (`HIGH` and `CRITICAL` fixable issues block the build).
5. Audits Terraform files with Checkov.
6. Connects over SSH to the EC2 host (`ap-southeast-2`), starts the inactive slot (`8081` or `8082`), and verifies `/health` before finishing.

## Catching and fixing CVE-2026-124747

Run #17 failed in Trivy because the Alpine 3.25.1 base image picked up `CVE-2026-124747` (`HIGH`, heap buffer overflow in `busybox` / `busybox-binsh` / `ssl_client` at `1.38.0-r9`, fixed in `1.38.0-r12`).

Added `apk update && apk upgrade --no-cache` in the `Dockerfile` right after `FROM` and pushed again. Run #18 passed both `build-and-verify` and `deploy`.

## Screenshots

### GitHub Actions — Run #18 green
![GitHub Actions Run 18](docs/github-actions-pass.png)

### Trivy failure that caught CVE-2026-124747
![Trivy scan output](docs/trivy-scan.png)

### EC2 container status & health check
![docker ps and curl health output](docs/health-check.png)

```text
CONTAINER ID   IMAGE                  COMMAND                  CREATED         STATUS                   PORTS                                         NAMES
f229e4377fce   devsecops-app:latest   "docker-entrypoint.s…"   4 minutes ago   Up 4 minutes (healthy)   0.0.0.0:8081->3000/tcp, [::]:8081->3000/tcp   app-blue
{"status":"UP","version":"1.0.0","environment":"blue"}
```

## Setup and teardown

Keep keys, `.tfstate`, `.tfvars`, and `.env` out of git (covered in `.gitignore`). Store `EC2_HOST`, `EC2_USER`, `EC2_SSH_KEY`, and scanner tokens in GitHub Actions secrets.

```bash
# 1. Provision EC2 (ap-southeast-2)
cd terraform
terraform init
terraform apply -var="ami_id=<AMI_ID>" -var="security_group_id=<SG_ID>"

# 2. On the EC2 host (Ubuntu 24.04)
sudo apt-get update && sudo apt-get install -y docker.io git
sudo usermod -aG docker ubuntu
# reconnect so group membership applies
git clone [https://github.com/karthik09-user/devsecops-pipeline.git](https://github.com/karthik09-user/devsecops-pipeline.git) ~/devsecops-pipeline

# 3. Temporarily open port 22 for the deploy job, run/re-run Actions, then lock port 22 back to My IP

# 4. Tear down when finished testing
cd terraform
terraform destroy -var="ami_id=<AMI_ID>" -var="security_group_id=<SG_ID>"
```

## Notes / next tweaks

- Put Nginx or Caddy in front of `8081` and `8082` so traffic doesn't depend on manual port checks.
- Swap SSH key auth for OIDC or SSM when moving past a lab setup.