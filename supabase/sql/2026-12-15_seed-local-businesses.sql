-- 2026-12-15_seed-local-businesses.sql
--
-- What it does: adds the first 9 real businesses to local_businesses.
--
-- Where they come from: the rows marked "Researched" in the Leads sheet
--   https://claude.ai/artifact/PEpeHzziNoMb62WyU8mbDg
-- Each one was checked against sources from 2025-26 and against reviews,
-- not visited. The sheet's "Research" and "Source" columns hold the evidence.
-- The bar a lead had to pass:
--   1. a 2025 or 2026 source shows it open, and no listing marks it closed;
--   2. one owner family, or one site with no sign of a chain or franchise,
--      and not run by the government;
--   3. an address visitors can find;
--   4. reviews or press that agree.
--
-- READ BEFORE YOU RUN:
-- - story, why_visit and hours_note are drafts written from those sources.
--   Change any wording you want, here or later with an UPDATE.
-- - TODO (Nihal): typical_spend_bd, latitude and longitude are NULL on
--   purpose. No source gave a spend figure or exact coordinates, and we
--   don't guess them.
-- - Rows go in with verified = true, so the public read policy
--   ("verified AND active") lets visitors see them. Nothing in the app
--   reads this table yet (roadmap item 2 does that).
--
-- Safe to run twice: a business whose name is already in the table is
-- skipped. Run it in the Supabase SQL Editor (it runs as postgres, which
-- RLS doesn't block). The last statement lists what is in the table.

begin;

insert into public.local_businesses
  (name, category, area, address, story, why_visit, hours_note, verified, verified_at)
select v.name, v.category, v.area, v.address, v.story, v.why_visit, v.hours_note, true, now()
from (values
  (
    'Haji''s Cafe (Haji Gahwa)',
    'food',
    'Manama Souq',
    '150 Government Road, Manama',
    'The Haji family has run this breakfast café in Manama Souq since 1950, and the third generation runs it now. Its bread comes out of a brick oven at the back.',
    'A full Bahraini breakfast: eggs with tomato, liver, balaleet and fresh tanoor bread, with karak tea.',
    'Daily, 6am to 8pm'
  ),
  (
    'Aloo Basheer',
    'food',
    'Manama Souq',
    'Bab Al Bahrain Avenue, Manama',
    'A tiny counter near Bab Al Bahrain that has sold potato snacks and samosas for more than 60 years. A cook from Pakistan who made Manama his home started it, and it has no branches.',
    'Potatoes with spicy chickpea sauce, and samosas, for very little money. Small and busy, so expect to stand.',
    'Daily, 8:30am to 12:30pm and 4pm to 9:30pm'
  ),
  (
    'Abdul Qadir Café',
    'food',
    'Manama Souq',
    'Near Bab Al Bahrain, Manama',
    'A Manama Souq café for about 60 years. When it had to leave its old building, regulars campaigned to save it, and it reopened near Bab Al Bahrain.',
    'Tea and its well-known bowls of chickpeas with salt and vinegar.',
    null
  ),
  (
    'Hussain Mohammed Showaiter Sweets',
    'food',
    'Muharraq',
    'Shaikh Hamad Avenue, Muharraq',
    'The Showaiter family has made halwa in Muharraq since around 1850 and opened its first shop there in 1920. The fifth generation runs it today.',
    'Fresh Bahraini halwa in an old shop with a wooden counter and Art Deco lamps.',
    null
  ),
  (
    'Naseef',
    'food',
    'Muharraq',
    'Road 1531, Muharraq',
    'Open since 1920 and best known for its mango ice cream. The Muharraq branch serves Bahraini breakfast and dishes by the sea.',
    'Mango ice cream and a sea view in Muharraq.',
    'Daily, 7am to 11pm'
  ),
  (
    'Al-Shughul Pottery Workshop',
    'craft',
    'A''ali',
    'A''ali pottery district',
    'A family pottery workshop in A''ali, the village known for its potters. They make modern pieces with the old methods, including the water jars Bahraini homes once used.',
    'Watch the potters at the wheel, then try the wheel or paint a piece yourself.',
    'Message them before you go.'
  ),
  (
    'Al Mahmood Pearls',
    'shopping',
    'Manama',
    'Moda Mall, Manama',
    'The Al Mahmood family has traded Bahrain''s natural pearls for generations and opened its first showroom in 1982. It works only with natural pearls from Bahrain.',
    'Jewellery made only with natural Bahraini pearls. Luxury prices.',
    null
  ),
  (
    'Mattar Jewellers',
    'shopping',
    'Seef',
    'Building 2210, Road 2827, Block 428, Seef',
    'A pearl-trading family business now in its sixth generation, still buying pearls straight from Gulf divers.',
    'Natural pearl jewellery, plus cufflinks and leather bags set with pearls. Luxury prices.',
    null
  ),
  (
    'Sameeh Pastries and Restaurant',
    'food',
    'Gudaibiya',
    'Qudaibiya Avenue, near Dasman Centre',
    'A busy Turkish and Arabic restaurant on Gudaibiya''s street of grills and shawarma stands, near Dasman Centre.',
    'Fresh bread, hummus and grills at low prices. Parking is hard, so walk or come by bus.',
    'From 7:30am daily; closing times differ between listings.'
  )
) as v(name, category, area, address, story, why_visit, hours_note)
where not exists (
  select 1 from public.local_businesses b where lower(b.name) = lower(v.name)
);

commit;

-- Check: 9 rows on the first run, still 9 if you run the file again.
select name, category, area, verified, active
from public.local_businesses
order by category, name;
