# Architecture

![Architecture diagram](images/architecture.svg)

## Design Goal

The assignment asks for a small language model deployed as a distributed worker mesh. The important part is not only that inference works, but that the workers are split across machines and private network boundaries are respected.

This solution uses AWS and divides the system into four EC2 instances:

| VM | Network | Public IP | Main responsibility |
| --- | --- | --- | --- |
| `gateway` | Public subnet | Yes | Public HTTP endpoint, nginx reverse proxy, and NAT instance |
| `engine` | Private subnet | No | iii engine, queue, state, HTTP trigger module |
| `caller-worker` | Private subnet | No | TypeScript worker that validates HTTP payloads and calls the inference RPC |
| `inference-worker` | Private subnet | No | Python worker that loads the GGUF model and generates responses |

## Network Boundary

The VPC is split into a public subnet and a private subnet. The public subnet has a route to an Internet Gateway. The private subnet has no public IP addresses and routes outbound traffic through the gateway VM acting as a NAT instance.

Security group rules enforce the boundary:

| Rule | Meaning |
| --- | --- |
| Gateway inbound `80` from `0.0.0.0/0` | Public JSON API |
| Gateway inbound `22` from `admin_cidr` | Operator SSH only from your IP |
| Private inbound `22` from gateway SG | Private VM access only through bastion |
| Private inbound `49134` self | iii RPC only among private machines |
| Private inbound `3111` from gateway SG | Gateway can reach iii HTTP trigger |

## Runtime Components

`iii engine` is the coordination layer. It accepts worker registrations over WebSocket on port `49134`, keeps queue/state modules alive, and exposes `iii-http` on port `3111`.

`caller-worker` registers two functions:

| Function | Purpose |
| --- | --- |
| `inference::get_response` | Validates the chat payload and calls the Python inference function |
| `http::run_inference_over_http` | Bound to `POST /v1/chat/completions`; converts HTTP requests into worker RPC |

`inference-worker` registers:

| Function | Purpose |
| --- | --- |
| `inference::run_inference` | Loads the Gemma GGUF model, applies the chat template, generates tokens, and returns JSON |

## Why This Satisfies the Assignment

The public internet never reaches worker VMs directly. The gateway receives the request, nginx forwards it to the private engine HTTP port, and iii dispatches the request over private RPC. The final response travels back through the same path as JSON.

