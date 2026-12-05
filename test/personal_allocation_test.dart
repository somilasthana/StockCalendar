import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stock_calendar/data/nse_holidays.dart';
import 'package:stock_calendar/expertpick/expert_opinion_memory.dart';
import 'package:stock_calendar/expertpick/expert_scrip.dart';
import 'package:stock_calendar/logic/dates.dart';
import 'package:stock_calendar/logic/personal_allocation.dart';
import 'package:stock_calendar/models/buy_series.dart';

void main() {
  final created = DateTime.utc(2026, 12, 4, 1);

  ExpertStock stock(String name, String code) =>
      ExpertStock(name: name, code: code);

  test('a holiday start moves the list onto the next open days', () {
    final buys = spreadPersonalAllocation(
      stocks: [stock('Stock A', 'AAA'), stock('Stock B', 'BBB')],
      start: DateTime(2026, 1, 26),
      end: DateTime(2026, 1, 28),
      authorName: 'Ada',
      publishedDate: '2026-01-02',
      title: 'Roadmap',
      createdAt: created,
    );

    expect(isNseHoliday(DateTime(2026, 1, 26)), isTrue);
    expect(
      buys.map((buy) => '${formatIsoDate(buy.anchorDate)} ${buy.symbol}'),
      ['2026-01-27 AAA', '2026-01-28 BBB'],
    );
    expect(buys.first.frequency, RepeatFrequency.none);
    expect(buys.first.numberOfShares, 1);
    expect(
      buys.first.notes,
      'Allocation by Ada based on YouTube suggestion published on '
      '2 Jan 2026 Title Roadmap',
    );
  });

  test('the list cycles until the end date and skips the weekend', () {
    final buys = spreadPersonalAllocation(
      stocks: [stock('Stock A', 'aaa'), stock('Stock B', 'BBB')],
      start: DateTime(2026, 1, 27),
      end: DateTime(2026, 2, 2),
      authorName: 'Ada',
      publishedDate: '2026-01-02',
      title: 'Roadmap',
      createdAt: created,
    );

    expect(
      buys.map((buy) => '${formatIsoDate(buy.anchorDate)} ${buy.symbol}'),
      [
        '2026-01-27 AAA',
        '2026-01-28 BBB',
        '2026-01-29 AAA',
        '2026-01-30 BBB',
        '2026-02-02 AAA',
      ],
    );
  });

  test('a year without a published holiday list is reported', () {
    expect(
      yearsWithoutNseHolidays(DateTime(2026, 12, 1), DateTime(2027, 1, 4)),
      [2027],
    );
  });

  test('the last expert opinion remembers which stocks were off', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const scrip = ExpertScrip(
      title: 'Roadmap',
      authorName: 'Ada',
      investmentFirm: 'Firm',
      description: '',
      publishedDate: '2026-01-02',
      youtubeUrl: '',
      stocks: [
        ExpertStock(name: 'Stock A', code: 'AAA'),
        ExpertStock(name: 'Stock B', code: 'BBB'),
      ],
    );
    await writeExpertOpinionMemory(
      prefs,
      label: 'Roadmap',
      stocks: scrip.stocks,
      included: const [true, false],
    );

    final memory = readExpertOpinionMemory(prefs);
    expect(memory?.label, 'Roadmap');
    expect(rememberedSwitches(scrip, memory!), [true, false]);
    expect(
      rememberedSwitches(
        const ExpertScrip(
          title: 'Roadmap',
          authorName: 'Ada',
          investmentFirm: 'Firm',
          description: '',
          publishedDate: '2026-01-02',
          youtubeUrl: '',
          stocks: [
            ExpertStock(name: 'Stock A', code: 'AAA'),
            ExpertStock(name: 'Stock C', code: 'CCC'),
          ],
        ),
        memory,
      ),
      [true, true],
    );
  });
}
