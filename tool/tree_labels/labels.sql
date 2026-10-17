-- Rows for tool/tree_labels/make_labels.py: every active tree with its active
-- QR token, in walking order (section, row, tree number). Run from the
-- Al-Wahat-Farm-supabase checkout:
--   npx supabase db query --linked -f <this file> > labels.json
-- The output holds the label tokens; keep it out of git.
select
  s.code as section_code,
  t.tree_code,
  t.row_number,
  t.tree_number,
  q.qr_token
from public.trees t
join public.farm_sections s on s.id = t.section_id
join public.tree_qr_codes q on q.tree_id = t.id and q.is_active
where t.is_active
order by s.sort_order, s.code, t.row_number, t.tree_number;
