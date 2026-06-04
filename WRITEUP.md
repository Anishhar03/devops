# Production Hardening and 100x Larger Model Plan

## What I Would Harden Before Production

The first production change would be access control. I would remove direct SSH access and use AWS Systems Manager Session Manager with instance profiles, audit logs, and no inbound port `22`. The gateway should be only an API entry point, not a general human-access path. I would also terminate TLS through an Application Load Balancer or API Gateway with ACM-managed certificates, enforce HTTPS, add AWS WAF, and apply request-size, timeout, and rate-limit policies before requests reach the worker mesh.

The second change would be dependency and model supply-chain control. The assignment keeps setup transparent by installing packages directly on each VM and downloading model weights at startup. In production, dependencies should come from pinned artifacts, signed container images, or an internal package mirror. Model weights should be pulled from a controlled S3 bucket or artifact registry with checksum verification. Private workers should not need broad outbound internet access after bootstrap.

The third change would be immutable releases. The current scripts are easy to read and redeploy for the assignment, but production should build AMIs or container images for the gateway, engine, caller worker, and inference worker. Immutable artifacts make rollbacks cleaner, reduce configuration drift, and allow promotion from staging to production without rerunning ad hoc package installation.

The fourth change would be observability. I would add structured logs, request IDs, model-load readiness checks, queue-depth metrics, latency histograms, traces across the gateway and worker calls, and synthetic smoke tests. The gateway should return a clear `503` when the engine or worker mesh is unavailable instead of waiting for a long timeout. Alerts should cover process crashes, high latency, error rate, disk pressure, memory pressure, and queue backlog.

The fifth change would be stronger cloud governance. Terraform state should use an encrypted remote backend with locking. IAM policies should be least privilege. EBS volumes should remain encrypted. Security groups should stay narrow. Secrets should live in AWS Secrets Manager or SSM Parameter Store, never in repo files or unit files.

## What I Would Do Differently If the Model Were 100x Larger

A model 100x larger changes this from a small CPU inference exercise into a dedicated model-serving platform. I would move the inference tier to GPU-backed instances or a managed GPU platform and use a purpose-built runtime such as vLLM, Text Generation Inference, Triton, or another optimized serving stack. Model weights should be preloaded from fast local NVMe, prewarmed EBS snapshots, or a model cache so cold starts do not dominate latency.

The worker mesh would need explicit capacity management. Instead of one Python inference worker, I would run a pool of model replicas behind an internal load balancer or queue. Routing should consider model version, GPU memory, queue depth, and request priority. The caller worker should enforce timeouts, cancellation, retries where safe, and backpressure so a few expensive prompts cannot exhaust the entire serving layer.

The API contract would also need to evolve. Larger models usually require streaming responses, stricter token budgets, tenant-level quotas, and possibly priority queues. The gateway would likely support Server-Sent Events for streaming chat completions and reject oversized requests before they consume GPU capacity.

For cost control, I would autoscale based on GPU utilization, queue depth, and p95 latency. If traffic is predictable, scheduled warm pools would reduce cold starts. If traffic is bursty, a minimum warm capacity plus scale-out policies would balance cost and user experience. I would also separate online inference from batch inference so long-running jobs cannot block interactive requests.

## Final Production Shape

The assignment solution is intentionally simple and VM-based. A production version would likely become:

```text
Client
  -> HTTPS ALB/API Gateway + WAF + auth
  -> private application gateway
  -> iii/control-plane services or queue
  -> autoscaled GPU inference pool
  -> observability, artifact registry, secrets manager, remote Terraform state
```

The key design principle would stay the same: keep model workers private, expose only a controlled API edge, make deployment reproducible, and make every operational action observable.

