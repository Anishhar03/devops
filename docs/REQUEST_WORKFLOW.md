# Request Workflow

![Request flow diagram](images/request-flow.svg)

## Step-by-Step Flow

1. A client sends a `POST /v1/chat/completions` request to the public gateway DNS name.
2. nginx on the gateway accepts the request and reverse-proxies it to `http://<engine-private-ip>:3111/v1/chat/completions`.
3. The iii engine receives the request through its `iii-http` module.
4. The HTTP trigger invokes the TypeScript function `http::run_inference_over_http`.
5. The caller worker validates that the body contains a non-empty `messages` array.
6. The caller worker triggers `inference::run_inference` through iii RPC.
7. The Python inference worker formats the prompt with the chat template and runs the GGUF model.
8. The inference worker returns an OpenAI-style JSON object with `choices`, `usage`, and `latency_ms`.
9. The response travels back through the caller worker, iii engine, nginx, and then to the client.

## API Schema

Request body:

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

Response body:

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
        "content": "A private subnet is a network segment..."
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

## Error Behavior

Invalid requests are rejected by the caller worker with a JSON error body and status code `400`. The most common invalid request is a missing or empty `messages` array.

If the model worker is still downloading dependencies or loading weights, requests may time out until the worker finishes its first startup. Use `scripts/logs.sh` to check service state.

