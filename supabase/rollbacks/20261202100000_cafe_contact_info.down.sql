-- Undo 20261202100000_cafe_contact_info.sql: re-run the guest_menu from
-- 20261115152941_separate_pos_qr_themes.sql first, then drop the column.
alter table public.restaurants drop constraint if exists restaurants_contact_info_check;
alter table public.restaurants drop column if exists contact_info;
