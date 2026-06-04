# Alchemyst DevOps Assignment Solution

This repository is a complete, reproducible solution for the Alchemyst DevOps internship assignment. It deploys the provided distributed inference prototype across multiple AWS VMs, keeps the model workers private, and exposes one public JSON API through an nginx gateway.

![Architecture diagram](docs/images/architecture.svg)

## What This Builds

| Layer | Component | Purpose |
| --- | --- | --- |
| Public edge | `gateway` EC2 VM | Public HTTP API, nginx reverse proxy, NAT instance for private outbound traffic |
| Private control plane | `engine` EC2 VM | iii engine, queue/state modules, HTTP trigger module |
| Private worker | `caller-worker` EC2 VM | TypeScript worker that validates API payloads and invokes model RPC |
| Private worker | `inference-worker` EC2 VM | Python worker that loads the GGUF model and returns chat-completion JSON |

The public internet can reach only the gateway. The engine and workers do not get public IP addresses and communicate through private subnet RPC.

## Repository Map

```text
api/                         Sample request and response JSON
docs/                        Diagrams, workflow, runbook, and technical explanations
infra/terraform/             AWS VPC, subnet, route table, security group, and EC2 IaC
scripts/deploy.sh            Copies the repo to VMs and installs services
scripts/install_*.sh         Per-role systemd installation scripts
scripts/smoke_test.sh        End-to-end JSON API test
scripts/logs.sh              Remote systemd and journal inspection
workers/caller-worker/       TypeScript iii worker
workers/inference-worker/    Python model iii worker
config.yaml                  iii engine configuration
WRITEUP.md                   Production hardening and 100x-model plan
```

## Architecture and Workflow Docs

- [Architecture](docs/ARCHITECTURE.md)
- [Request workflow](docs/REQUEST_WORKFLOW.md)
- [Deployment runbook](docs/DEPLOYMENT_RUNBOOK.md)
- [Technical explainer](docs/TECHNICAL_EXPLAINER.md)
- [Command reference](docs/COMMAND_REFERENCE.md)
- [Production hardening writeup](WRITEUP.md)

## API Contract

Endpoint:

```text
POST /v1/chat/completions
Content-Type: application/json
```

Request:

```json
{
  "messages": [
    {
      "role": "user",
      "content": "Explain private subnets in one paragraph."
    }
  ],
  "max_new_tokens": 96,
  "temperature": 0.2
}
```

Response:

```json
{
  "id": "chatcmpl-8f9c7c08f6d24a2b",
  "object": "chat.completion",
  "model": "ggml-org/gemma-3-270m-GGUF/gemma-3-270m-Q8_0.gguf",
  "created": 1780570000,
  "choices": [
    {
      "index": 0,
      "message": {
        "role": "assistant",
        "content": "A private subnet is a network segment whose instances do not receive public IP addresses..."
      },
      "finish_reason": "stop"
    }
  ],
  "usage": {
    "prompt_tokens": 18,
    "completion_tokens": 54,
    "total_tokens": 72
  },
  "latency_ms": 4210
}
```

## Prerequisites

- AWS account with permissions to create VPC, EC2, security groups, route tables, and key pairs.
- AWS credentials configured locally.
- Terraform `>= 1.6`.
- Bash-compatible shell.
- SSH key pair.
- `curl` and `jq` for smoke testing.

## Deploy From Scratch

1. Clone this repository and enter it:

```bash
git clone https://github.com/Anishhar03/devops.git
cd devops
```

2. Create Terraform variables:

```bash
cp infra/terraform/terraform.tfvars.example infra/terraform/terraform.tfvars
```

3. Edit `infra/terraform/terraform.tfvars`:

```hcl
aws_region      = "us-east-1"
project_name    = "alchemyst-devops"
admin_cidr      = "YOUR_PUBLIC_IP/32"
public_key_path = "~/.ssh/id_rsa.pub"
```

Use your real public IP for `admin_cidr`. This keeps SSH restricted to you.

4. Provision AWS infrastructure:

```bash
terraform -chdir=infra/terraform init
terraform -chdir=infra/terraform plan
terraform -chdir=infra/terraform apply
```

5. Deploy the engine and workers:

```bash
bash scripts/deploy.sh ~/.ssh/id_rsa
```

The first inference-worker startup can take several minutes because it installs Python packages and downloads the GGUF model.

6. Run an end-to-end smoke test:

```bash
bash scripts/smoke_test.sh
```

You can also check the gateway before the model worker is ready:

```bash
curl -sS "$(terraform -chdir=infra/terraform output -raw health_url)" | jq .
```

7. Inspect logs if anything is not ready:

```bash
bash scripts/logs.sh ~/.ssh/id_rsa
```

8. Destroy the stack when finished:

```bash
terraform -chdir=infra/terraform destroy
```

## Quick Curl

After deployment:

```bash
API_URL="$(terraform -chdir=infra/terraform output -raw api_url)"

curl -sS -X POST "$API_URL" \
  -H 'Content-Type: application/json' \
  -d @api/sample-request.json | jq .
```

## Network Hygiene

- Only the gateway VM gets a public IP.
- Public inbound traffic is limited to:
  - TCP `80` on the gateway for JSON API calls.
  - TCP `22` on the gateway from `admin_cidr`.
- Private VMs allow SSH only from the gateway security group.
- iii RPC port `49134` is private-only.
- iii HTTP trigger port `3111` is reachable only from the gateway security group.
- Private VMs use the gateway as a NAT instance for package and model downloads.

## Local Checks

Run lightweight local checks before deploying:

```bash
bash scripts/check_local.sh
```

This validates sample JSON, Python syntax, TypeScript build when dependencies are installed, and Terraform formatting/validation when Terraform is available.

## Useful Debug Commands

SSH to the gateway:

```bash
ssh -i ~/.ssh/id_rsa ec2-user@$(terraform -chdir=infra/terraform output -raw gateway_public_ip)
```

SSH to the private engine through the gateway:

```bash
ssh -i ~/.ssh/id_rsa \
  -J ec2-user@$(terraform -chdir=infra/terraform output -raw gateway_public_ip) \
  ec2-user@$(terraform -chdir=infra/terraform output -raw engine_private_ip)
```

Restart services:

```bash
sudo systemctl restart alchemyst-iii-engine
sudo systemctl restart alchemyst-caller-worker
sudo systemctl restart alchemyst-inference-worker
sudo systemctl restart nginx
```

## Assumptions

- AWS is used because the assignment allows AWS or GCP.
- Amazon Linux 2023 is used for all VMs.
- `t3.large` is the default inference VM because the Python model worker needs more memory than a tiny instance during dependency/model loading.
- HTTP is used for the assignment demo endpoint. Production should use TLS through an ALB, API Gateway, or another managed edge.
