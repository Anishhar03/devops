# Technical Explainer

## Terraform

Terraform is infrastructure as code. Instead of creating cloud resources manually from the AWS console, this repo describes the target infrastructure in `.tf` files. Terraform compares that desired state with the real AWS account and creates, updates, or destroys resources.

Key files:

| File | Meaning |
| --- | --- |
| `infra/terraform/versions.tf` | Pins Terraform and AWS provider requirements |
| `infra/terraform/variables.tf` | Defines configurable values such as region, CIDRs, key path, and instance types |
| `infra/terraform/main.tf` | Creates the VPC, subnets, route tables, security groups, and instances |
| `infra/terraform/outputs.tf` | Prints useful values such as public API URL and private IPs |
| `infra/terraform/terraform.tfvars.example` | Template for local deployment settings |

## VPC

A Virtual Private Cloud is an isolated AWS network. Here it owns the address range `10.42.0.0/16`. Subnets divide that network into smaller zones.

The public subnet contains the gateway. The private subnet contains the engine and workers. The private subnet has no directly public resources.

## Security Groups

Security groups are virtual firewalls attached to EC2 instances. This project uses separate security groups for the gateway and the private machines. The rules are intentionally narrow so the worker mesh is reachable only inside the VPC.

## NAT Instance

Private machines still need outbound internet during setup for packages and model weights. A NAT instance lets private VMs initiate outbound connections while preventing the internet from initiating inbound connections to those private VMs.

This assignment uses the gateway as a NAT instance to keep the architecture simple and inexpensive. In production, a managed NAT Gateway or private artifact mirrors would usually be better.

## nginx

nginx runs on the gateway and acts as a reverse proxy. It accepts public HTTP traffic on port `80` and forwards only the inference route to the private engine:

```text
/v1/chat/completions -> http://<engine-private-ip>:3111/v1/chat/completions
```

nginx also exposes `/health` so the gateway can be checked quickly.

## iii Engine and Workers

The iii engine coordinates distributed functions. Workers connect to it over WebSocket and register functions by name. When one function triggers another, iii routes that call to the worker that owns the target function.

In this project:

| Worker | Registered function | Language |
| --- | --- | --- |
| Caller worker | `http::run_inference_over_http` | TypeScript |
| Caller worker | `inference::get_response` | TypeScript |
| Inference worker | `inference::run_inference` | Python |

## systemd

systemd keeps long-running services alive on Linux. Each role has an install script that writes a unit file under `/etc/systemd/system/`, enables it, and starts it.

Services:

| Service | Runs on | Meaning |
| --- | --- | --- |
| `alchemyst-iii-engine` | engine VM | Starts the iii engine with `config.yaml` |
| `alchemyst-caller-worker` | caller VM | Starts the TypeScript worker |
| `alchemyst-inference-worker` | inference VM | Starts the Python model worker |
| `nginx` | gateway VM | Starts the public reverse proxy |

## GGUF Model

GGUF is a model file format commonly used for local inference. The Python worker downloads `gemma-3-270m-Q8_0.gguf`, loads it through Hugging Face `transformers`, and generates text from the chat prompt.

## OpenAI-Style Response

The response shape mirrors the familiar chat-completion pattern:

| Field | Meaning |
| --- | --- |
| `id` | Unique completion identifier |
| `object` | Type of response |
| `model` | Model identifier and GGUF filename |
| `choices` | Generated assistant message |
| `usage` | Prompt, completion, and total token counts |
| `latency_ms` | Time spent inside model generation |

This makes the endpoint easier to integrate with existing clients.

