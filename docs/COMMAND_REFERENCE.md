# Command Reference

This file explains the commands used by the project and what each part means.

## Terraform

You can run the long commands directly or use the Makefile shortcuts. The shortcuts are only wrappers around the same commands.

```bash
terraform -chdir=infra/terraform init
```

Initializes Terraform inside `infra/terraform`. The `-chdir` flag tells Terraform to run from that folder even if your shell is at the repo root. `init` downloads the AWS provider and prepares the working directory.

```bash
terraform -chdir=infra/terraform plan
```

Shows what Terraform will create or change before touching AWS resources.

```bash
terraform -chdir=infra/terraform apply
```

Creates or updates AWS resources. Terraform will ask for confirmation before applying the plan.

```bash
terraform -chdir=infra/terraform output -raw api_url
```

Prints the public API URL without quotes. Scripts use this to call the deployed gateway.

```bash
terraform -chdir=infra/terraform destroy
```

Deletes the resources created by Terraform. Use this when you are finished testing to avoid cloud costs.

Equivalent shortcuts:

| Shortcut | Underlying command |
| --- | --- |
| `make tf-init` | `terraform -chdir=infra/terraform init` |
| `make tf-plan` | `terraform -chdir=infra/terraform plan` |
| `make tf-apply` | `terraform -chdir=infra/terraform apply` |
| `make destroy` | `terraform -chdir=infra/terraform destroy` |

## Deployment

```bash
bash scripts/deploy.sh ~/.ssh/id_rsa
```

Runs the deployment script and passes the private SSH key path. The script uses Terraform outputs to find each VM, copies the repo bundle, and installs services.

Important pieces inside `deploy.sh`:

| Command | Meaning |
| --- | --- |
| `mktemp` | Creates a temporary tarball path |
| `tar -czf` | Compresses the repository into one archive |
| `scp` | Copies the archive to VMs |
| `ssh -J` | Uses the gateway as a jump host for private VMs |
| `sudo bash install_*.sh` | Installs the correct systemd service on each VM |

Equivalent shortcut:

```bash
make deploy SSH_KEY=~/.ssh/id_rsa
```

## Smoke Test

```bash
bash scripts/smoke_test.sh
```

Reads the Terraform `api_url` output and sends a sample JSON request to the deployed API.

The `curl` flags mean:

| Flag | Meaning |
| --- | --- |
| `-sS` | Silent mode but still show errors |
| `-X POST` | Use the HTTP POST method |
| `-H 'Content-Type: application/json'` | Tell the server the body is JSON |
| `-d @api/sample-request.json` | Send the checked-in sample request file as the JSON body |

Equivalent shortcut:

```bash
make smoke
```

## Logs

```bash
bash scripts/logs.sh ~/.ssh/id_rsa
```

Connects to the gateway and private VMs to show service status and logs.

Important commands used by the script:

| Command | Meaning |
| --- | --- |
| `systemctl --no-pager --full status <service>` | Shows whether a service is running |
| `journalctl -u <service> -n 80` | Shows the last 80 log lines for a service |
| `ssh -J gateway private-host` | Connects to private hosts through the gateway |

Equivalent shortcut:

```bash
make logs SSH_KEY=~/.ssh/id_rsa
```

## Local Validation

```bash
bash scripts/check_local.sh
```

Runs lightweight checks that do not create cloud resources. It validates JSON samples, compiles the Python worker, checks TypeScript dependencies if installed, and runs Terraform formatting/validation if Terraform is available.

Equivalent shortcut:

```bash
make validate
```

## Direct API Call

```bash
API_URL="$(terraform -chdir=infra/terraform output -raw api_url)"
```

Stores the public API URL in a shell variable named `API_URL`.

```bash
curl -sS -X POST "$API_URL" \
  -H 'Content-Type: application/json' \
  -d @api/sample-request.json | jq .
```

Sends the sample request file to the endpoint and formats the JSON response with `jq`.
