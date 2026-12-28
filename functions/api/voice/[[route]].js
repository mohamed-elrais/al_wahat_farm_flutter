// Cloudflare Pages Function for /api/voice/*, the voice assistant (see
// server/voice.mjs and VOICE_ASSISTANT.md).
import { handleVoiceRequest } from '../../../server/voice.mjs';

export const onRequest = (context) => handleVoiceRequest(context.request, context.env);
