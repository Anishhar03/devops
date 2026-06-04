# Deployment Runbook

![Deployment flow diagram](images/deployment-flow.svg)

This runbook is the shortest reliable path from a fresh cloud account to a working public JSON endpoint.

## Prerequisites

Install these tools on your local machine:

| Tool | Why it is needed |
| --- | --- |
| Terraform `>= 1.6` | Creates the VPC, routes, security groups, key pair, and EC2 instances |
| AWS CLI credentials | Lets Terraform call AWS APIs |
| Bash shell | Runs deployment and smoke-test scripts |
| SSH key pair | Allows secure access to the gateway and private VMs |
| `curl` and `jq` | Tests the final API |

## 1. Configure Terraform

```bash
cp infra/terraform/terraform.tfvars.example infra/terraform/terraform.tfvars
```

Edit `infra/terraform/terraform.tfvars`:

```hcl
aws_region      = "us-east-1"
project_name    = "alchemyst-devops"
admin_cidr      = "YOUR_PUBLIC_IP/32"
public_key_path = "~/.ssh/id_rsa.pub"
```

Use your real public IP in `admin_cidr`. This keeps SSH restricted to you instead of exposing port `22` globally.

## 2. Provision Infrastructure

```bash
terraform -chdir=infra/terraform init
terraform -chdir=infra/terraform plan
terraform -chdir=infra/terraform apply
```

Terraform creates the VPC, subnets, route tables, security groups, key pair, and four EC2 instances.

## 3. Deploy Services

```bash
bash scripts/deploy.sh ~/.ssh/id_rsa
```

The deploy script:

1. Reads Terraform outputs for VM IP addresses.
2. Creates a tarball of this repository.
3. Copies the tarball to the gateway directly.
4. Copies the tarball to private VMs through `ProxyJump`.
5. Installs the iii engine, caller worker, inference worker, and nginx gateway as systemd services.

The inference worker can take several minutes on first boot because it installs Python dependencies and downloads the GGUF model.

## 4. Smoke Test

Check the gateway health endpoint:

```bash
curl -sS "$(terraform -chdir=infra/terraform output -raw health_url)" | jq .
```

Then test the complete model path:

```bash
bash scripts/smoke_test.sh
```

Expected behavior: the script prints a formatted JSON response with a `choices[0].message.content` value.

## 5. Inspect Logs

```bash
bash scripts/logs.sh ~/.ssh/id_rsa
```

This checks systemd status and recent journal lines for all services through the gateway bastion.

## 6. Destroy

```bash
terraform -chdir=infra/terraform destroy
```

This removes the cloud resources created by the assignment.
