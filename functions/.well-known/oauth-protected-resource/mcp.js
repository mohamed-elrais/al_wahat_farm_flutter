// Protected resource metadata for /mcp (RFC 9728). The 401 from /mcp points
// Claude here to find the sign-in server (see server/mcp.mjs).
import { handleProtectedResourceMetadata } from '../../../server/mcp.mjs';

export const onRequest = (context) =>
  handleProtectedResourceMetadata(context.request, context.env);
