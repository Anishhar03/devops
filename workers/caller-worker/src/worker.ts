import { Logger, registerWorker } from 'iii-sdk';

type ChatMessage = {
  role: 'system' | 'user' | 'assistant';
  content: string;
};

type ChatPayload = {
  messages: ChatMessage[];
  max_new_tokens?: number;
  temperature?: number;
};

const iii = registerWorker(process.env.III_URL ?? 'ws://localhost:49134');
const logger = new Logger();

function isObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function validatePayload(payload: unknown): ChatPayload {
  if (!isObject(payload)) {
    throw new Error('Request body must be a JSON object.');
  }

  if (!Array.isArray(payload.messages) || payload.messages.length === 0) {
    throw new Error('Request body must include a non-empty messages array.');
  }

  const messages = payload.messages.map((message, index) => {
    if (!isObject(message)) {
      throw new Error(`messages[${index}] must be an object.`);
    }

    if (!['system', 'user', 'assistant'].includes(String(message.role))) {
      throw new Error(`messages[${index}].role must be system, user, or assistant.`);
    }

    if (typeof message.content !== 'string' || message.content.trim().length === 0) {
      throw new Error(`messages[${index}].content must be a non-empty string.`);
    }

    return {
      role: message.role as ChatMessage['role'],
      content: message.content,
    };
  });

  const maxNewTokens =
    typeof payload.max_new_tokens === 'number' && Number.isFinite(payload.max_new_tokens)
      ? Math.max(1, Math.min(Math.floor(payload.max_new_tokens), 2048))
      : 256;

  const temperature =
    typeof payload.temperature === 'number' && Number.isFinite(payload.temperature)
      ? Math.max(0, Math.min(payload.temperature, 2))
      : 0.2;

  return {
    messages,
    max_new_tokens: maxNewTokens,
    temperature,
  };
}

iii.registerFunction('inference::get_response', async (payload: unknown) => {
  const normalized = validatePayload(payload);
  logger.info('inference::get_response called in TypeScript', normalized);

  return iii.trigger({
    function_id: 'inference::run_inference',
    payload: normalized,
  });
});

iii.registerFunction(
  'http::run_inference_over_http',
  async (payload: { body?: unknown }) => {
    try {
      const result = await iii.trigger({
        function_id: 'inference::get_response',
        payload: payload.body,
      });

      logger.info('HTTP inference request completed');
      return {
        status_code: 200,
        body: result,
        headers: { 'Content-Type': 'application/json' },
      };
    } catch (error) {
      const message = error instanceof Error ? error.message : 'Unknown inference error';
      logger.error('HTTP inference request failed', { message });
      return {
        status_code: 400,
        body: { error: message },
        headers: { 'Content-Type': 'application/json' },
      };
    }
  },
);

iii.registerTrigger({
  type: 'http',
  function_id: 'http::run_inference_over_http',
  config: { api_path: '/v1/chat/completions', http_method: 'POST' },
});

logger.info('Caller worker started - listening for calls');
