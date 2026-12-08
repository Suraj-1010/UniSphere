-- Sample international universities seed for UniSphere Phase 2
INSERT INTO public.universities (name, country, city, domain, is_verified)
VALUES
  ('Massachusetts Institute of Technology', 'United States', 'Cambridge', 'mit.edu', TRUE),
  ('Stanford University', 'United States', 'Stanford', 'stanford.edu', TRUE),
  ('University of Oxford', 'United Kingdom', 'Oxford', 'ox.ac.uk', TRUE),
  ('University of Toronto', 'Canada', 'Toronto', 'utoronto.ca', TRUE),
  ('Technical University of Munich', 'Germany', 'Munich', 'tum.de', TRUE),
  ('Indian Institute of Technology Bombay', 'India', 'Mumbai', 'iitb.ac.in', TRUE),
  ('University of Tokyo', 'Japan', 'Tokyo', 'u-tokyo.ac.jp', TRUE),
  ('Seoul National University', 'South Korea', 'Seoul', 'snu.ac.kr', TRUE),
  ('University of Melbourne', 'Australia', 'Melbourne', 'unimelb.edu.au', TRUE),
  ('University of Lagos', 'Nigeria', 'Lagos', 'unilag.edu.ng', TRUE),
  ('University of São Paulo', 'Brazil', 'São Paulo', 'usp.br', TRUE),
  ('National University of Singapore', 'Singapore', 'Singapore', 'nus.edu.sg', TRUE)
ON CONFLICT (domain) DO NOTHING;
