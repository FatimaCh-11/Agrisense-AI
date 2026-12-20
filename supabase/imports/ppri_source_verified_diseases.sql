-- Prepared, idempotent import. Run only after the schema migration and approval.
-- Deliberately does not update any existing disease row, including approved rows.
insert into public.diseases_kb (
  crop_type, name_en, name_ur, symptoms, causes,
  organic_treatment, chemical_treatment, prevention, favorable_weather,
  severity_guide, source_reference, is_sample_data, pathogen_scientific_name,
  source_name, source_verified, source_verified_at, spreading_nature,
  source_notes, publication_date, agronomist_review_status,
  agronomist_review_checklist
)
select x.crop_type::public.crop_type, x.name_en, '', x.symptoms, x.pathogen,
       '', '', '', '{}'::jsonb, '{}'::jsonb, x.source_url, false,
       x.pathogen, x.source_name, true, now(), x.spread, x.source_notes,
       x.publication_date::date, 'pending', '{}'::jsonb
from (values
  ('wheat','Loose smut','', 'Ustilago tritici','Air & seed borne','Punjab Agriculture Department — Plant Pathology Research Institute (PPRI), Faisalabad','https://agripunjab.gov.pk/ppri-achievements','PPRI published crop, disease, pathogen and spreading nature. Symptoms and management are not supplied by this row.',null),
  ('wheat','Karnal bunt','', 'Tilletia indica','Seed borne','Punjab Agriculture Department — Plant Pathology Research Institute (PPRI), Faisalabad','https://agripunjab.gov.pk/ppri-achievements','PPRI published crop, disease, pathogen and spreading nature. Symptoms and management are not supplied by this row.',null),
  ('wheat','Yellow rust','Small yellow pustules arranged in parallel lines on leaves.','Puccinia striiformis f. sp. tritici','Wind-borne','Punjab Agriculture Department — Ziraat Nama, 15 January 2026','https://www.agripunjab.gov.pk/system/files/ZN%2015th%20January%202026.pdf','The official advisory describes yellow rust symptoms and wind spread. No treatment recommendation imported.','2026-01-15'),
  ('wheat','Brown rust','Scattered brown rust pustules on leaf surfaces.','Puccinia recondita f. sp. tritici','Wind and rain spread','Punjab Agriculture Department — Ziraat Nama, 15 January 2026','https://www.agripunjab.gov.pk/system/files/ZN%2015th%20January%202026.pdf','The official advisory describes symptoms and spread. No treatment recommendation imported.','2026-01-15'),
  ('sugarcane','Red rot','', 'Colletotrichum falcatum','Seed & soil borne','Punjab Agriculture Department — Plant Pathology Research Institute (PPRI), Faisalabad','https://agripunjab.gov.pk/ppri-achievements','PPRI published crop, disease, pathogen and spreading nature. Symptoms and management are not supplied by this row.',null),
  ('sugarcane','Whip smut','', 'Sporisorium scitamineum','Seed & soil borne','Punjab Agriculture Department — Plant Pathology Research Institute (PPRI), Faisalabad','https://agripunjab.gov.pk/ppri-achievements','PPRI published crop, disease, pathogen and spreading nature. Symptoms and management are not supplied by this row.',null),
  ('maize','Stalk rot','', 'Fusarium graminearum','Soil borne','Punjab Agriculture Department — Plant Pathology Research Institute (PPRI), Faisalabad','https://agripunjab.gov.pk/ppri-achievements','PPRI table lists this causal organism and soil-borne nature. A separate Punjab maize manual reports a multi-agent stalk-rot complex; the published PPRI attribution is preserved verbatim and should be reviewed.',null),
  ('rice','Blast','', 'Pyricularia oryzae','Air & seed borne','Punjab Agriculture Department — Plant Pathology Research Institute (PPRI), Faisalabad','https://agripunjab.gov.pk/ppri-achievements','PPRI published crop, disease, pathogen and spreading nature. Symptoms and management are not supplied by this row.',null),
  ('rice','Sheath blight','', 'Rhizoctonia solani','Soil borne','Punjab Agriculture Department — Plant Pathology Research Institute (PPRI), Faisalabad','https://agripunjab.gov.pk/ppri-achievements','PPRI published crop, disease, pathogen and spreading nature. Symptoms and management are not supplied by this row.',null),
  ('rice','Brown leaf spot','', 'Bipolaris oryzae','Air & seed borne','Punjab Agriculture Department — Plant Pathology Research Institute (PPRI), Faisalabad','https://agripunjab.gov.pk/ppri-achievements','PPRI published crop, disease, pathogen and spreading nature. Symptoms and management are not supplied by this row.',null),
  ('rice','Stem rot','', 'Sclerotium oryzae','Soil borne','Punjab Agriculture Department — Plant Pathology Research Institute (PPRI), Faisalabad','https://agripunjab.gov.pk/ppri-achievements','PPRI published crop, disease, pathogen and spreading nature. Symptoms and management are not supplied by this row.',null),
  ('rice','Bacterial blight','', 'Xanthomonas oryzae pv oryzae','Air & soil borne','Punjab Agriculture Department — Plant Pathology Research Institute (PPRI), Faisalabad','https://agripunjab.gov.pk/ppri-achievements','PPRI published crop, disease, pathogen and spreading nature. Symptoms and management are not supplied by this row.',null),
  ('cotton','Bacterial blight','', 'Xanthomonas axonopodis pv malvacearum','Air & soil borne','Punjab Agriculture Department — Plant Pathology Research Institute (PPRI), Faisalabad','https://agripunjab.gov.pk/ppri-achievements','PPRI nomenclature is preserved as published; a Punjab cotton plan uses Xanthomonas citri pv. malvacearum. Taxonomic equivalence requires agronomist review.',null),
  ('potato','Late blight','Small spots on leaves may turn brown or black; source describes late blight symptoms.','Phytophthora infestans','', 'Punjab Agriculture Department — Potato Production Plan 2026–27','https://agripunjab.gov.pk/system/files/Production%20Plan%20Potato%202026-27.pdf','Official crop production plan; symptoms/pathogen only. No pesticide instructions imported.',null)
) as x(crop_type,name_en,symptoms,pathogen,spread,source_name,source_url,source_notes,publication_date)
where not exists (
  select 1 from public.diseases_kb d
   where d.crop_type = x.crop_type::public.crop_type
     and lower(btrim(d.name_en)) = lower(btrim(x.name_en))
)
on conflict (crop_type, name_en) do nothing;
