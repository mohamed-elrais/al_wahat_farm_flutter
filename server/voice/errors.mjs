// Errors every model adapter throws, so the voice endpoint handles them the
// same way whichever provider answers.

// The model answered with an error that a retry later may fix: quota or
// rate limit, the provider is down, or it timed out.
export class ModelUnavailableError extends Error {
  constructor(message, { status, retryAfterSeconds } = {}) {
    super(message);
    this.name = 'ModelUnavailableError';
    this.status = status;
    this.retryAfterSeconds = retryAfterSeconds;
  }
}

// The request or the configuration is wrong (bad key, bad model name,
// refused input). Retrying the same thing won't help.
export class ModelRequestError extends Error {
  constructor(message, { status } = {}) {
    super(message);
    this.name = 'ModelRequestError';
    this.status = status;
  }
}

// The provider refused to answer this content (safety block).
export class ModelBlockedError extends Error {
  constructor(message) {
    super(message);
    this.name = 'ModelBlockedError';
  }
}
