# Claude connector (MCP server)

Lets people use Al Wahat Farm from Claude: ask about tasks, tree issues,
inspections, plans and stock, and make the same changes the app makes. It is
a remote MCP server at **https://al-wahat-farm.pages.dev/mcp**, served by the
same Cloudflare Pages project as the web app. Planned on 2026-12-22.

Every call runs as the signed-in person with their own Supabase token, so row
level security and the RPCs' role checks decide what is allowed, exactly as in
the app (owner, observer_owner, agricultural_engineer, worker, accountant).
Nothing can be deleted through it.

## Files

| File | What it does |
|---|---|
| `functions/mcp.js` | Pages Function for `POST /mcp` |
| `functions/.well-known/oauth-protected-resource/mcp.js` (and `index.js`) | Protected resource metadata (RFC 9728) |
| `server/mcp.mjs` | Token check, rate limit, audit log, MCP transport |
| `server/mcp_tools.mjs` | The 55 tools (18 read, 37 write) |
| `server/inspection_route.mjs` | Port of `InspectionRoutePlanner` (route version 3) for `create_section_inspection`; keep it in step with the Dart planner |
| `server/*.test.mjs` | `npm run test:server` |
| `web/oauth/consent/` | Consent page (static, supabase-js); `config.js` is written by `tool/build_web.sh` |
| `web/vendor/supabase-js-2.121.0.js` | supabase-js for the consent page (see `web/vendor/README.md`) |
| `package.json` | npm packages for the Pages Functions; `tool/deploy_web.sh` runs `npm ci` |

The database side (audit log, no deletes from connected apps) is in
Al-Wahat-Farm-supabase, migration
`20261222110000_mcp_audit_log_and_no_oauth_deletes.sql`.

## Sign-in

Supabase Auth's OAuth 2.1 server issues the tokens. Claude registers itself
with dynamic client registration, sends the person to Supabase, Supabase sends
them to the consent page (Site URL + `/oauth/consent`), and they sign in and
approve there. The consent page keeps its own short session in
`sessionStorage`, so it never touches the app's session.

`/mcp` accepts only tokens that:

1. come from this project (`iss` = `SUPABASE_URL/auth/v1`),
2. carry `client_id` (issued to a connected app, so an app session can't be
   replayed here),
3. Supabase Auth accepts (`GET /auth/v1/user`, as `server/photos.mjs` does),
   for the same user as the token's `sub`.

The token is then forwarded to Supabase so RLS applies. It is never sent
anywhere else, and no service-role key is used.

Known gap: Supabase's OAuth tokens carry `aud: authenticated`, so the server
can't bind them to the MCP URL by audience. It checks issuer and `client_id`
instead.

## Tools

Reads: `list_farms` (with your role and the people you can assign),
`list_sections`, `find_tree`, `get_tree_offshoots`,
`get_tree_offshoot_history`, `get_tree_photos`,
`list_tree_issues`, `get_tree_issue`, `list_tasks`, `get_task`,
`list_inventory`, `check_plan_inventory`, `get_operations_calendar`,
`list_operation_plans`, `get_owner_dashboard`, `list_inspections`,
`list_planting_pits`, `list_notifications`.

Writes (each takes an `opId`, passed as `p_op_id` where the RPC takes one):

- Tasks: `create_farm_task`, `assign_task`, `start_task`, `complete_task`*,
  `cancel_tasks`*, `review_task`, `add_task_photo`, `stop_weed_follow_ups`*,
  `reverse_task_inventory`* (there is no delete: deleting a task stays in
  the app, for the owner)
- Tree issues: `report_tree_issue`, `add_tree_issue_photo`, `claim_tree_issue`,
  `assign_tree_issue`, `change_issue_severity`, `create_issue_fix_task`,
  `resolve_tree_issue`, `mark_issue_unable_to_fix`, `dismiss_tree_issue`*
- Trees: `set_tree_health`, `set_tree_grade`, `set_tree_offshoots`
- Inspections: `create_section_inspection`, `approve_inspection_review`
- Operation plans: `create_operation_plan`, `update_operation_plan`*,
  `generate_tasks_now`*
- Inventory: `create_inventory_category`, `update_inventory_category`,
  `create_inventory_item` (with an optional photo), `update_inventory_item`,
  `set_inventory_item_photo`, `record_inventory`
- Planting pits: `create_planting_pit`, `set_planting_pit_status`
- Farm: `create_farm`*
- Account: `set_language`, `mark_notifications_read`

\* Marked `destructiveHint` in Claude: they close or change things people rely
on. Set every write tool to need approval in Claude (Customize > Connectors >
Al Wahat Farm).

Left out on purpose: every delete, replacing an operation plan's targets
(`update_operation_plan` always sends `p_replace_targets = false`), and push
subscriptions.

Photos: the photo tools take the image as base64 and store it through the same
rules as `/api/photos` (`{user}/{farm}/{task}/mcp-{opId}.jpg`), so they work
only when Claude has the image as data. Inventory item photos go to
`{user}/{farm}/inventory/mcp-{opId}.jpg`, the only form the database accepts
for them (`private.is_valid_inventory_image_path`), and are saved with
`update_inventory_item`'s `p_image_path`, as the app's item form does. Setting a
new photo keeps the old file, since the connector never deletes.

## Safety

- No delete tools. In the database, a restrictive policy on every public table
  and on `storage.objects` refuses deletes from any token with `client_id`, and
  `delete_push_subscription` refuses such tokens. `/api/photos` refuses
  deletes from them too. A database test fails if a new table misses the
  policy.
- `public.mcp_audit_log`: one row per tool call (user, client, tool, opId,
  result id or error, time), written with the caller's token, readable by
  owners and observer owners of the caller's farms, never changed or deleted
  through the API. It never holds tokens or tool inputs.
- At most 120 calls a minute per person per Worker instance.
- Text from the farm (notes, names) is data; each tool does one fixed job.

## Setting it up (the owner's steps)

Staging and production share one database, so these are done once, by hand:

1. Merge the Supabase PR and run its migration (`supabase db push`), then
   `supabase test db`.
2. Supabase dashboard:
   - Authentication > OAuth Server: turn it on, Authorization Path
     `/oauth/consent`, allow dynamic client registration.
   - Authentication > URL Configuration: Site URL
     `https://al-wahat-farm.pages.dev`.
   - Asymmetric JWT signing keys (RS256 or ES256) if the project still uses
     HS256.
   - Check `GET https://<project-ref>.supabase.co/.well-known/oauth-authorization-server/auth/v1`
     lists a `registration_endpoint` and `S256`.
3. Cloudflare: `npx wrangler pages secret put MCP_PUBLIC_URL --project-name al-wahat-farm`
   with `https://al-wahat-farm.pages.dev/mcp`, then `tool/deploy_web.sh main`.
4. Check production:
   - `curl -i -X POST https://al-wahat-farm.pages.dev/mcp` returns 401 with
     `WWW-Authenticate: Bearer resource_metadata=...`.
   - `curl https://al-wahat-farm.pages.dev/.well-known/oauth-protected-resource/mcp`
     returns the JSON. If Pages doesn't serve the `.well-known` path, set the
     `MCP_RESOURCE_METADATA_URL` secret to another route that serves
     `handleProtectedResourceMetadata`.
   - `https://al-wahat-farm.pages.dev/oauth/consent/` shows "This link has no
     connection request".
5. In Claude: Customize > Connectors > Add custom connector, URL
   `https://al-wahat-farm.pages.dev/mcp`, connect, sign in and approve on the
   consent page. Set the write tools to need approval.

Local check before deploying: `npm ci`, `npm run test:server`, then
`npx wrangler pages dev build/web` and the MCP Inspector
(`npx @modelcontextprotocol/inspector`) against `http://localhost:8788/mcp`.

## Testing on the shared database

Use the test account. Every record Claude creates while testing has **TEST**
at the start of its title or name ("TEST irrigation section 4"), or in its
notes where it has no name. The connector never deletes them; remove them by
hand afterwards. `mcp_audit_log` lists each one with its id and time.
