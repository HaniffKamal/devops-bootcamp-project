# DevOps Bootcamp — Final Project (HaniffKamal)

Infrastructure as Code on AWS with **Terraform**, configuration with **Ansible** (run from a private
Ansible controller over **SSH inside the VPC**), the app shipped as a **Docker** image from a
**private ECR**, monitoring with **Prometheus + Grafana**, and **Cloudflare** in front of everything.
GitHub Actions publishes these docs and deploys new images (OIDC, no AWS keys stored in GitHub).

## Live URLs

| What | URL | How it is served |
|---|---|---|
| Web app | <https://web.haniffkamal.my> | Cloudflare proxy (SSL Flexible) → Elastic IP → nginx container on port 80 |
| Monitoring (Grafana) | <https://monitoring.haniffkamal.my> | Cloudflare Tunnel → `grafana:3000` (no inbound port on the server) |
| Documentation (this README) | <https://docs.haniffkamal.my> | GitHub Pages, deployed by GitHub Actions, custom domain |

## Architecture

```
                         Internet / users
                                │
                    ┌───────────▼────────────┐
                    │       Cloudflare        │  web.haniffkamal.my  (A → EIP, proxied, SSL Flexible)
                    │  DNS + proxy + Tunnel   │  monitoring.haniffkamal.my (CNAME → tunnel)
                    └─────┬─────────────▲─────┘  docs.haniffkamal.my (CNAME → GitHub Pages)
              HTTP :80    │             │ outbound-only tunnel
┌─ AWS ap-southeast-1 ────┼─────────────┼──────────────────────────────────────────────┐
│ devops-vpc 10.0.0.0/24  │             │                                              │
│ ┌ public 10.0.0.0/25 ───▼──────────┐  │   ┌ private 10.0.0.128/25 ─────────────────┐ │
│ │ devops-web-server 10.0.0.5 (EIP) │  │   │ devops-ansible-controller 10.0.0.135   │ │
│ │  • ship container (from ECR)     │◄─┼───┤  • ansible-core (SSH → .5 and .136)    │ │
│ │  • node_exporter :9100           │  │   │ devops-monitoring-server 10.0.0.136    │ │
│ │ NAT gateway · IGW                │◄─┼───┤  • prometheus · grafana · cloudflared  │ │
│ └──────────────────────────────────┘  └───┴────────────────────────────────────────┘ │
│  S3: devops-bootcamp-terraform-haniffkamal (state)   ECR: devops-bootcamp/final-project-haniffkamal │
│  SSM Parameter Store: ssh-private-key · tunnel-token · grafana-admin-password (stored by hand)     │
└──────────────────────────────────────────────────────────────────────────────────────┘
```

| Server | Subnet | Private IP | Type | Security group |
|---|---|---|---|---|
| devops-web-server | public | 10.0.0.5 + Elastic IP | t3.micro | devops-public-sg: 80 ← 0.0.0.0/0, 9100 ← 10.0.0.136/32, 22 ← 10.0.0.0/24 |
| devops-ansible-controller | private | 10.0.0.135 | t3.small | devops-private-sg: 22 ← 10.0.0.0/24 |
| devops-monitoring-server | private | 10.0.0.136 | t3.small | devops-private-sg: 22 ← 10.0.0.0/24 |

Port 22 is open **only inside the VPC** (10.0.0.0/24): the Ansible controller uses it to reach the web
and monitoring servers. People reach the servers through AWS Systems Manager Session Manager (every
server has the SSM instance profile), so no port is opened to the internet for administration.

## Repository layout

```
.
├── app/                 # the web app (Vite) + multi-stage Dockerfile (node:22-slim → nginx:1.29-alpine)
├── terraform/
│   ├── backend.tf       # S3 remote state + native lock file
│   ├── provider.tf      # AWS provider + default tags
│   ├── variables.tf     # every input has a default (see terraform.tfvars.example)
│   ├── vpc.tf           # VPC, subnets, IGW, NAT (terraform-aws-modules/vpc)
│   ├── security_groups.tf # devops-public-sg / devops-private-sg
│   ├── ec2.tf           # 3 servers, fixed private IPs, EIP for web
│   ├── iam.tf           # one EC2 role: SSM core + ECR push/pull
│   ├── ecr.tf           # private ECR repository
│   ├── templates/       # controller-userdata.sh.tftpl (Ansible bootstrap at first boot)
│   └── github_oidc.tf   # GitHub Actions OIDC deploy role
├── ansible/
│   ├── ansible.cfg      # SSH inside the VPC, project-local roles/collections
│   ├── requirements.yaml # pinned Galaxy roles + collections
│   ├── inventory.ini    # hand-maintained (private IPs, SSH as ubuntu)
│   ├── playbook.yaml    # host setup: Docker (geerlingguy.docker), ECR login, node_exporter
│   ├── deploy.yaml      # build + push image to ECR on the controller, run it on the web server
│   └── monitoring.yaml  # monitoring server: Docker, secrets from SSM, Compose stack
├── monitoring/          # compose.yaml, prometheus.yaml.j2, Grafana provisioning, dashboards/
├── docs/screenshots/    # evidence screenshots used below
└── .github/workflows/   # build-push-deploy, pages
```

## Step-by-step

### 0. Prerequisites
AWS CLI v2 + Session Manager plugin, Terraform ≥ 1.15, and the domain `haniffkamal.my` on Cloudflare.
Cloudflare (DNS, SSL/TLS and the tunnel) is configured in the Cloudflare dashboard (step 5).

```bash
export AWS_REGION=ap-southeast-1
```

### 1. Things created by hand (before Terraform)
* **State bucket:** create the S3 bucket `devops-bootcamp-terraform-haniffkamal` in the S3 console.
* **Key pair:** the controller SSHes to the other servers with this key.
  ```bash
  ssh-keygen -t ed25519 -f ~/.ssh/devops-final -N ''
  aws ec2 import-key-pair --key-name devops-final-haniffkamal --public-key-material fileb://~/.ssh/devops-final.pub
  aws ssm put-parameter --name /devops-bootcamp/final-project-haniffkamal/ssh-private-key \
    --type SecureString --value file://~/.ssh/devops-final --region ap-southeast-1
  ```
* **Grafana admin password:**
  ```bash
  aws ssm put-parameter --name /devops-bootcamp/final-project-haniffkamal/grafana-admin-password \
    --type SecureString --value '<PASSWORD>' --region ap-southeast-1
  ```
* **Tunnel token:** see step 5.

### 2. Provision everything
```bash
cd terraform
terraform init                         # S3 backend with native lock file (use_lockfile)
terraform plan
terraform apply
terraform output
```
Terraform creates the VPC, both security groups, the three servers with fixed IPs, the IAM role,
the ECR repository, and the GitHub OIDC deploy role. The controller's
user-data installs Ansible and the AWS CLI, copies the SSH key from SSM to `/root/.ssh/id_ed25519`,
and clones this repository.

### 3. Configure servers from the Ansible controller (not from the laptop)
```bash
aws ssm start-session --target "$(terraform output -raw controller_instance_id)"
sudo -i
cd /opt/devops-bootcamp-project && git pull
cd ansible
ansible-galaxy install -r requirements.yaml
ansible-playbook playbook.yaml deploy.yaml monitoring.yaml   # 1st run: changes
ansible-playbook playbook.yaml deploy.yaml monitoring.yaml   # 2nd run: changed=0 → idempotent
```
The controller connects to `10.0.0.5` and `10.0.0.136` over SSH as `ubuntu`, inside the VPC.
`monitoring.yaml` reads the Cloudflare tunnel token from SSM, so create the
tunnel (step 5) before the first run.

What the three playbooks do:
1. **playbook.yaml**: installs Docker with the `geerlingguy.docker` role on the web server and the controller, and installs node_exporter on the web server with `prometheus.prometheus.node_exporter`.
2. **deploy.yaml**: on the controller, builds the image from `app/`, tags it with the git commit SHA and pushes it to private ECR. It skips the build if that tag already exists, which keeps the run idempotent. Then, on the web server, it pulls the image from ECR and runs it on port 80.
3. **monitoring.yaml**: installs Docker on the monitoring server with the same role (so all three servers run Docker), reads the tunnel token and Grafana password from SSM, sends the files in `monitoring/` to `/opt/monitoring`, then starts Prometheus, Grafana and cloudflared with Docker Compose.

### 4. Monitoring
* Prometheus scrapes `10.0.0.5:9100` (CPU, memory, disk from node_exporter). Port 9100 only accepts traffic from `10.0.0.136/32`.
* `prometheus.yaml` (rendered from `monitoring/prometheus.yaml.j2`) is bind-mounted into the Prometheus container, and Grafana data is kept in the `grafana-data` volume.
* Grafana is provisioned with a Prometheus data source and the *Web Server — Node Overview* dashboard. The exported dashboard JSON is in [`docs/grafana/`](docs/grafana/).
* Grafana has no public port. It is reachable only through the Cloudflare Tunnel at monitoring.haniffkamal.my.

### 5. Cloudflare (dashboard)
* **SSL/TLS → Overview → Flexible**: visitors use HTTPS to Cloudflare, and Cloudflare uses HTTP to the origin on port 80.
* **DNS:** `web` A record → the Elastic IP (`terraform output web_public_ip`), proxied.
* **Tunnel:** Zero Trust → Networks → Tunnels → create a *Cloudflared* tunnel `devops-monitoring-haniffkamal`.
  Its token is stored in SSM (never in Git) and read by `monitoring.yaml`, which runs `cloudflared` as a container next to Grafana:
  ```bash
  aws ssm put-parameter \
    --name /devops-bootcamp/final-project-haniffkamal/tunnel-token \
    --type SecureString \
    --value '<TUNNEL_TOKEN>' \
    --region ap-southeast-1
  ```
  Public hostname `monitoring.haniffkamal.my` → service `HTTP` `grafana:3000`. Cloudflare creates the
  `monitoring` CNAME → `<tunnel-id>.cfargotunnel.com` itself. The tunnel is outbound-only, so no inbound port is opened.
* **DNS:** `docs` CNAME → `haniffkamal.github.io`, DNS only, so GitHub can issue the Pages certificate.

### 6. CI/CD (GitHub Actions)

| Workflow | Trigger | What it does |
|---|---|---|
| `build-push-deploy.yaml` | push to main (`app/**`, `ansible/**`) | Builds the image and pushes `:<sha>` and `:latest` to ECR. Then uses SSM Run Command to ask the controller to run `deploy.yaml --limit web` with the new tag. |
| `pages.yaml` | push to main (`README.md`, `docs/**`) | Publishes this README to GitHub Pages at docs.haniffkamal.my |

Repository variables used: `AWS_DEPLOY_ROLE_ARN`, `CONTROLLER_INSTANCE_ID`
(no stored secrets: AWS access is through OIDC).

## Security design
* **SSH only inside the VPC.** Port 22 accepts 10.0.0.0/24 only; the controller holds the key. People use SSM Session Manager.
* **IAM role on the instances, no access keys:** one EC2 role with SSM core and ECR push/pull.
* **No long-lived AWS keys in GitHub.** The deploy workflow uses an OIDC role that only works from `main`.
* **Secrets** (SSH key, tunnel token, Grafana password) are SecureStrings in SSM Parameter Store, stored by hand and read at run time. They are never committed.
* **Terraform state** is kept in S3, with locking through an S3 lock file.

## Screenshots

| # | Evidence | Screenshot |
|---|---|---|
| 1 | S3 state bucket + `terraform init` with S3 backend | ![](docs/screenshots/01-s3-backend.png) |
| 2 | VPC, subnets, route tables, NAT, IGW | ![](docs/screenshots/02-vpc.png) |
| 3 | Security groups (public / private rules) | ![](docs/screenshots/03-security-groups.png) |
| 4 | EC2 instances with fixed private IPs + IAM roles | ![](docs/screenshots/04-ec2.png) |
| 5 | Ansible run from the controller | ![](docs/screenshots/05-ansible-run1.png) |
| 6 | Second run `changed=0` (idempotent) | ![](docs/screenshots/06-ansible-idempotent.png) |
| 7 | Image in private ECR | ![](docs/screenshots/07-ecr.png) |
| 8 | Web app on https://web.haniffkamal.my | ![](docs/screenshots/08-web.png) |
| 9 | Cloudflare DNS records | ![](docs/screenshots/09-cloudflare-dns.png) |
| 10 | Cloudflare SSL/TLS = Flexible | ![](docs/screenshots/10-cloudflare-ssl.png) |
| 11 | Cloudflare Tunnel healthy | ![](docs/screenshots/11-cloudflare-tunnel.png) |
| 12 | Prometheus target `10.0.0.5:9100` UP | ![](docs/screenshots/12-prometheus-targets.png) |
| 13 | Grafana dashboard (CPU, memory, disk) | ![](docs/screenshots/13-grafana.png) |
| 14 | GitHub Actions: build/push/deploy + pages green | ![](docs/screenshots/14-actions.png) |
| 16 | GitHub Pages with custom domain | ![](docs/screenshots/16-pages.png) |

## Teardown
```bash
cd terraform && terraform destroy
aws ssm delete-parameters --region ap-southeast-1 --names \
  /devops-bootcamp/final-project-haniffkamal/tunnel-token \
  /devops-bootcamp/final-project-haniffkamal/grafana-admin-password \
  /devops-bootcamp/final-project-haniffkamal/ssh-private-key
aws ec2 delete-key-pair --key-name devops-final-haniffkamal
# then delete the tunnel and the web/monitoring/docs DNS records in the Cloudflare dashboard,
# and empty and delete the state bucket in the S3 console if no longer needed.
```
