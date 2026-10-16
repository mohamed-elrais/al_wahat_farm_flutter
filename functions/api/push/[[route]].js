// Cloudflare Pages Function for /api/push/* (see server/push.mjs).
import { handlePushRequest } from '../../../server/push.mjs';

export const onRequest = (context) =>
  handlePushRequest(context.request, context.env);
