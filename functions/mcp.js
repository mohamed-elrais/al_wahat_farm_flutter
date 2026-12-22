// Cloudflare Pages Function for /mcp, the Claude connector (see server/mcp.mjs
// and MCP_CONNECTOR.md).
import { handleMcpRequest } from '../server/mcp.mjs';

export const onRequest = (context) => handleMcpRequest(context.request, context.env);
