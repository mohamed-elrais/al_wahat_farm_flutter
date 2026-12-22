// The same metadata at the root path, for clients that look there first.
import { handleProtectedResourceMetadata } from '../../../server/mcp.mjs';

export const onRequest = (context) =>
  handleProtectedResourceMetadata(context.request, context.env);
