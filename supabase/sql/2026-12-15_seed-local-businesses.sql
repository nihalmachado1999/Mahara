-- 2026-12-15_seed-local-businesses.sql
--
-- What it does: adds the first 14 places to local_businesses: 13
-- businesses, with Emmawash's two branches as one row each.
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
-- - TODO (Nihal): typical_spend_bd is NULL on purpose for all 14. Google
--   gives a range per person (BHD 1-5 for Emmawash and Tamiya World), not
--   one figure, and we don't pick a number for you. Coordinates are set for
--   the two Emmawash branches and Tamiya World, from the map pins and plus
--   codes Nihal sent; the rest are NULL.
-- - Danet Altawawish, Emmawash, Apple Restaurant and Tamiya World were
--   added after Nihal confirmed them (map pins, screenshots, "still open")
--   on 15 Dec.
-- - Rows go in with verified = true, so the public read policy
--   ("verified AND active") lets visitors see them. Nothing in the app
--   reads this table yet (roadmap item 2 does that).
--
-- Safe to run twice: a business whose name is already in the table is
-- skipped. Run it in the Supabase SQL Editor (it runs as postgres, which
-- RLS doesn't block). The last statement lists what is in the table.

begin;

insert into public.local_businesses
  (name, category, area, address, latitude, longitude, story, why_visit, hours_note, verified, verified_at)
select v.name, v.category, v.area, v.address, v.latitude, v.longitude, v.story, v.why_visit, v.hours_note, true, now()
from (values
  (
    'Haji''s Cafe (Haji Gahwa)',
    'food',
    'Manama Souq',
    '150 Government Road, Manama',
    null::double precision,
    null::double precision,
    'The Haji family has run this breakfast café in Manama Souq since 1950, and the third generation runs it now. Its bread comes out of a brick oven at the back.',
    'A full Bahraini breakfast: eggs with tomato, liver, balaleet and fresh tanoor bread, with karak tea.',
    'Daily, 6am to 8pm'
  ),
  (
    'Aloo Basheer',
    'food',
    'Manama Souq',
    'Bab Al Bahrain Avenue, Manama',
    null::double precision,
    null::double precision,
    'A tiny counter near Bab Al Bahrain that has sold potato snacks and samosas for more than 60 years. A cook from Pakistan who made Manama his home started it, and it has no branches.',
    'Potatoes with spicy chickpea sauce, and samosas, for very little money. Small and busy, so expect to stand.',
    'Daily, 8:30am to 12:30pm and 4pm to 9:30pm'
  ),
  (
    'Abdul Qadir Café',
    'food',
    'Manama Souq',
    'Near Bab Al Bahrain, Manama',
    null::double precision,
    null::double precision,
    'A Manama Souq café for about 60 years. When it had to leave its old building, regulars campaigned to save it, and it reopened near Bab Al Bahrain.',
    'Tea and its well-known bowls of chickpeas with salt and vinegar.',
    null
  ),
  (
    'Hussain Mohammed Showaiter Sweets',
    'food',
    'Muharraq',
    'Shaikh Hamad Avenue, Muharraq',
    null::double precision,
    null::double precision,
    'The Showaiter family has made halwa in Muharraq since around 1850 and opened its first shop there in 1920. The fifth generation runs it today.',
    'Fresh Bahraini halwa in an old shop with a wooden counter and Art Deco lamps.',
    null
  ),
  (
    'Naseef',
    'food',
    'Muharraq',
    'Road 1531, Muharraq',
    null::double precision,
    null::double precision,
    'Open since 1920 and best known for its mango ice cream. The Muharraq branch serves Bahraini breakfast and dishes by the sea.',
    'Mango ice cream and a sea view in Muharraq.',
    'Daily, 7am to 11pm'
  ),
  (
    'Al-Shughul Pottery Workshop',
    'craft',
    'A''ali',
    'A''ali pottery district',
    null::double precision,
    null::double precision,
    'A family pottery workshop in A''ali, the village known for its potters. They make modern pieces with the old methods, including the water jars Bahraini homes once used.',
    'Watch the potters at the wheel, then try the wheel or paint a piece yourself.',
    'Message them before you go.'
  ),
  (
    'Al Mahmood Pearls',
    'shopping',
    'Manama',
    'Moda Mall, Manama',
    null::double precision,
    null::double precision,
    'The Al Mahmood family has traded Bahrain''s natural pearls for generations and opened its first showroom in 1982. It works only with natural pearls from Bahrain.',
    'Jewellery made only with natural Bahraini pearls. Luxury prices.',
    null
  ),
  (
    'Mattar Jewellers',
    'shopping',
    'Seef',
    'Building 2210, Road 2827, Block 428, Seef',
    null::double precision,
    null::double precision,
    'A pearl-trading family business now in its sixth generation, still buying pearls straight from Gulf divers.',
    'Natural pearl jewellery, plus cufflinks and leather bags set with pearls. Luxury prices.',
    null
  ),
  (
    'Sameeh Pastries and Restaurant',
    'food',
    'Gudaibiya',
    'Qudaibiya Avenue, near Dasman Centre',
    null::double precision,
    null::double precision,
    'A busy Turkish and Arabic restaurant on Gudaibiya''s street of grills and shawarma stands, near Dasman Centre.',
    'Fresh bread, hummus and grills at low prices. Parking is hard, so walk or come by bus.',
    'From 7:30am daily; closing times differ between listings.'
  ),
  (
    'Danet Altawawish',
    'food',
    'Manama Souq',
    'Manama Souq, a short walk south of Bab Al Bahrain',
    null::double precision,
    null::double precision,
    'A traditional Bahraini restaurant and café in Manama Souq, its walls hung with old photos and antiques.',
    'Bahraini breakfast and grills at fair prices. Reviewers single out the kebabs and the mahyawa with cheese bread.',
    'Opens 7am daily.'
  ),
  (
    'Emmawash (Abu Saiba)',
    'food',
    'Abu Saiba',
    'Building 155, Road 6905, Block 469, Abu Saiba',
    26.2185846,
    50.5103032,
    'A no-frills Bahraini breakfast restaurant on Budaiya Highway in Abu Saiba, the main branch of two.',
    'Bahraini breakfast staples: chicken liver, kheema, lentils and fresh bread, plus balaleet and potato with egg.',
    'Mornings, from 6am.'
  ),
  (
    'Emmawash (Hamala)',
    'food',
    'Hamala',
    'Road 90, Block 1014, Hamala',
    26.145938,
    50.490313,
    'The Hamala branch of Emmawash, a no-frills Bahraini breakfast restaurant.',
    'Bahraini breakfast staples: chicken liver, kheema, lentils and fresh bread, plus balaleet and potato with egg.',
    'Mornings, from 6am.'
  ),
  (
    'Tamiya World',
    'food',
    'Manama',
    'Road 1413, Block 314, Manama',
    26.229062,
    50.578937,
    'A tamiya (falafel) sandwich shop in central Manama, open from the late afternoon.',
    'Falafel sandwiches for well under a dinar, to eat in or take away.',
    'Opens 5pm.'
  ),
  (
    'Apple Restaurant',
    'food',
    'Manama',
    'King Abdulaziz Street, Manama',
    null::double precision,
    null::double precision,
    'A Manama restaurant on King Abdulaziz Street that regulars have come back to for years, best known for its shawarma and roosi.',
    'Shawarma and roosi, the two things it is known for.',
    'Listed as open 10am to midnight.'
  )
) as v(name, category, area, address, latitude, longitude, story, why_visit, hours_note)
where not exists (
  select 1 from public.local_businesses b where lower(b.name) = lower(v.name)
);

commit;

-- Check: 14 rows on the first run, still 14 if you run the file again.
-- If you already ran an earlier version that had a single 'Emmawash' row,
-- delete that row first or it stays as a duplicate of the two branches.
select name, category, area, verified, active
from public.local_businesses
order by category, name;
