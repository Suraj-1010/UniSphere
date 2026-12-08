/// University directory entity mapped from `public.universities`.
class UniversityEntity {
  const UniversityEntity({
    required this.id,
    required this.name,
    required this.country,
    this.city,
    this.domain,
    this.isVerified = true,
  });

  final String id;
  final String name;
  final String country;
  final String? city;
  final String? domain;
  final bool isVerified;
}
