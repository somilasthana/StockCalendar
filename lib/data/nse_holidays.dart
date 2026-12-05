import '../logic/dates.dart';

/// Years whose equity holidays are copied from an NSE capital-market circular.
///
/// 2023: NSE/CMTR/54757. 2024: NSE/CMTR/59722. 2025: NSE/CMTR/65587.
/// 2026: NSE/CMTR/71775. A date the circular lists as a trading holiday is
/// closed here, including a Diwali Laxmi Pujan day when that date is itself
/// listed as a holiday. Weekend holidays are omitted because weekends are
/// already closed. 2027 has no published list yet.
const publishedNseHolidayYears = {2023, 2024, 2025, 2026};

/// First and last year the personal-portfolio date menus offer.
const firstPortfolioYear = 2023;
const lastPortfolioYear = 2027;

const _holidays = {
  '2023-01-26',
  '2023-03-07',
  '2023-03-30',
  '2023-04-04',
  '2023-04-07',
  '2023-04-14',
  '2023-05-01',
  '2023-06-28',
  '2023-08-15',
  '2023-09-19',
  '2023-10-02',
  '2023-10-24',
  '2023-11-14',
  '2023-11-27',
  '2023-12-25',
  '2024-01-26',
  '2024-03-08',
  '2024-03-25',
  '2024-03-29',
  '2024-04-11',
  '2024-04-17',
  '2024-05-01',
  '2024-06-17',
  '2024-07-17',
  '2024-08-15',
  '2024-10-02',
  '2024-11-01',
  '2024-11-15',
  '2024-12-25',
  '2025-02-26',
  '2025-03-14',
  '2025-03-31',
  '2025-04-10',
  '2025-04-14',
  '2025-04-18',
  '2025-05-01',
  '2025-08-15',
  '2025-08-27',
  '2025-10-02',
  '2025-10-21',
  '2025-10-22',
  '2025-11-05',
  '2025-12-25',
  '2026-01-26',
  '2026-03-03',
  '2026-03-26',
  '2026-03-31',
  '2026-04-03',
  '2026-04-14',
  '2026-05-01',
  '2026-05-28',
  '2026-06-26',
  '2026-09-14',
  '2026-10-02',
  '2026-10-20',
  '2026-11-10',
  '2026-11-24',
  '2026-12-25',
};

bool isNseHoliday(DateTime date) {
  return _holidays.contains(formatIsoDate(dateOnly(date)));
}

/// Saturday, Sunday, or a published NSE trading holiday.
bool isMarketClosed(DateTime date) {
  return isWeekend(date) || isNseHoliday(date);
}

/// Years in the inclusive range that have no published NSE holiday list.
List<int> yearsWithoutNseHolidays(DateTime from, DateTime to) {
  final start = dateOnly(from);
  final end = dateOnly(to);
  if (end.isBefore(start)) return const [];
  final years = <int>[];
  for (var year = start.year; year <= end.year; year++) {
    if (!publishedNseHolidayYears.contains(year)) years.add(year);
  }
  return years;
}
