class GovtHoliday {
  final int month;
  final int day;
  final String name;

  const GovtHoliday({
    required this.month,
    required this.day,
    required this.name,
  });
}

class HolidayService {
  static const List<String> supportedRegions = [
    'India',
    'United States',
    'United Kingdom',
    'None',
  ];

  /// Returns government holidays for the given [year], [month] (1-12), and [region].
  static List<GovtHoliday> getHolidaysForMonth({
    required int year,
    required int month,
    String region = 'India',
  }) {
    if (region == 'None') return const [];

    final all = _holidaysByRegion(year, region);
    return all.where((h) => h.month == month).toList()
      ..sort((a, b) => a.day.compareTo(b.day));
  }

  static List<GovtHoliday> _holidaysByRegion(int year, String region) {
    switch (region) {
      case 'United States':
        return [
          const GovtHoliday(month: 1, day: 1, name: "New Year's Day"),
          GovtHoliday(month: 1, day: _nthWeekday(year, 1, DateTime.monday, 3), name: 'MLK Jr. Day'),
          GovtHoliday(month: 2, day: _nthWeekday(year, 2, DateTime.monday, 3), name: "Presidents' Day"),
          GovtHoliday(month: 5, day: _lastWeekday(year, 5, DateTime.monday), name: 'Memorial Day'),
          const GovtHoliday(month: 6, day: 19, name: 'Juneteenth'),
          const GovtHoliday(month: 7, day: 4, name: 'Independence Day'),
          GovtHoliday(month: 9, day: _nthWeekday(year, 9, DateTime.monday, 1), name: 'Labor Day'),
          GovtHoliday(month: 10, day: _nthWeekday(year, 10, DateTime.monday, 2), name: 'Columbus Day'),
          const GovtHoliday(month: 11, day: 11, name: 'Veterans Day'),
          GovtHoliday(month: 11, day: _nthWeekday(year, 11, DateTime.thursday, 4), name: 'Thanksgiving Day'),
          const GovtHoliday(month: 12, day: 25, name: 'Christmas Day'),
        ];
      case 'United Kingdom':
        return [
          const GovtHoliday(month: 1, day: 1, name: "New Year's Day"),
          GovtHoliday(month: 5, day: _nthWeekday(year, 5, DateTime.monday, 1), name: 'Early May Bank Holiday'),
          GovtHoliday(month: 5, day: _lastWeekday(year, 5, DateTime.monday), name: 'Spring Bank Holiday'),
          GovtHoliday(month: 8, day: _lastWeekday(year, 8, DateTime.monday), name: 'Summer Bank Holiday'),
          const GovtHoliday(month: 12, day: 25, name: 'Christmas Day'),
          const GovtHoliday(month: 12, day: 26, name: 'Boxing Day'),
        ];
      case 'India':
      default:
        return [
          const GovtHoliday(month: 1, day: 1, name: "New Year's Day"),
          const GovtHoliday(month: 1, day: 14, name: 'Makar Sankranti / Pongal'),
          const GovtHoliday(month: 1, day: 26, name: 'Republic Day'),
          if (year == 2026) const GovtHoliday(month: 3, day: 4, name: 'Holi'),
          if (year == 2027) const GovtHoliday(month: 3, day: 22, name: 'Holi'),
          if (year == 2028) const GovtHoliday(month: 3, day: 11, name: 'Holi'),
          if (year == 2026) const GovtHoliday(month: 4, day: 3, name: 'Good Friday'),
          if (year == 2027) const GovtHoliday(month: 3, day: 26, name: 'Good Friday'),
          const GovtHoliday(month: 4, day: 14, name: 'Ambedkar Jayanti'),
          const GovtHoliday(month: 5, day: 1, name: 'Labour Day'),
          const GovtHoliday(month: 8, day: 15, name: 'Independence Day'),
          const GovtHoliday(month: 10, day: 2, name: 'Gandhi Jayanti'),
          if (year == 2026) const GovtHoliday(month: 10, day: 20, name: 'Dussehra'),
          if (year == 2027) const GovtHoliday(month: 10, day: 9, name: 'Dussehra'),
          if (year == 2026) const GovtHoliday(month: 11, day: 8, name: 'Diwali'),
          if (year == 2027) const GovtHoliday(month: 10, day: 29, name: 'Diwali'),
          if (year == 2028) const GovtHoliday(month: 10, day: 17, name: 'Diwali'),
          const GovtHoliday(month: 12, day: 25, name: 'Christmas Day'),
        ];
    }
  }

  static int _nthWeekday(int year, int month, int weekday, int n) {
    final first = DateTime(year, month, 1);
    final diff = (weekday - first.weekday + 7) % 7;
    return 1 + diff + (n - 1) * 7;
  }

  static int _lastWeekday(int year, int month, int weekday) {
    final lastDay = DateTime(year, month + 1, 0);
    final diff = (lastDay.weekday - weekday + 7) % 7;
    return lastDay.day - diff;
  }
}
