import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/saved_portfolio.dart';

/// Named portfolios stored on the phone, one book per account.
class PortfolioStore {
  PortfolioStore(this._prefs);

  final SharedPreferences _prefs;

  String _key(String userId) => 'portfolios_$userId';

  PortfolioBook? read(String userId) {
    final raw = _prefs.getString(_key(userId));
    if (raw == null || raw.isEmpty) return null;
    try {
      return PortfolioBook.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String userId, PortfolioBook book) {
    return _prefs.setString(_key(userId), jsonEncode(book.toJson()));
  }
}
