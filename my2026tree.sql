-- Xoá toàn bộ lời chúc test (chạy trong Supabase > SQL Editor > Run)
-- Bước 1 (tuỳ chọn): xem trước đang có gì
-- select id, name, message, created_at from public.wishes order by id;

-- Bước 2: xoá hết + reset bộ đếm id về 1
truncate table public.wishes restart identity;
truncate table public.wish_attempts restart identity;

-- Các hàm add_wish / list_wishes vẫn nguyên, ai chúc tiếp thì vẫn lưu bình thường.
