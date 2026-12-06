import 'dart:convert';
import 'package:http/http.dart' as http;
import '../utils/formatters.dart';

/// 每日公開匯率 API 回傳結果（所有匯率皆已換算為「1 單位外幣 = 多少台幣」）
class DailyExchangeRateResult {
  const DailyExchangeRateResult({
    required this.ratesToTwd,
    required this.updatedDate,
    required this.sourceName,
  });

  /// 例如 `{'JPY': 0.2118, 'USD': 32.45, 'KRW': 0.0235, ...}`
  final Map<String, double> ratesToTwd;
  final String updatedDate; // YYYY-MM-DD
  final String sourceName;
}

/// 免費、免金鑰、非 Google 的每日匯率抓取服務
/// 主站：`open.er-api.com`（每日更新，免費免 API Key）
/// 備援：`cdn.jsdelivr.net` 託管之開源 `fawazahmed0/currency-api`
class ExchangeRateService {
  ExchangeRateService({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  static const Duration _timeout = Duration(seconds: 8);
  static const List<String> supportedCodes = [
    'JPY',
    'USD',
    'KRW',
    'EUR',
    'HKD',
  ];

  static final Uri _primaryUri = Uri.parse(
    'https://open.er-api.com/v6/latest/TWD',
  );
  static final Uri _fallbackUri = Uri.parse(
    'https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/twd.json',
  );

  /// 依序向公開匯率 API 抓取最新每日匯率；若兩者皆失敗則拋出例外（由呼叫端退回快取匯率）
  Future<DailyExchangeRateResult> fetchDailyRatesToTwd() async {
    try {
      return await _fetchFromOpenErApi();
    } catch (_) {
      return await _fetchFromCurrencyApiFallback();
    }
  }

  Future<DailyExchangeRateResult> _fetchFromOpenErApi() async {
    final response = await _client
        .get(_primaryUri, headers: const {'Accept': 'application/json'})
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw Exception('Open ER-API HTTP ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Open ER-API 回傳格式異常');
    }

    final rawRates = decoded['rates'];
    if (rawRates is! Map) {
      throw const FormatException('Open ER-API 缺少 rates 欄位');
    }

    final ratesToTwd = <String, double>{};
    for (final code in supportedCodes) {
      final perTwd = (rawRates[code] as num?)?.toDouble();
      if (perTwd != null && perTwd > 0) {
        ratesToTwd[code] = _roundRate(1.0 / perTwd);
      }
    }

    if (ratesToTwd.isEmpty) {
      throw const FormatException('Open ER-API 未包含支援幣別匯率');
    }

    return DailyExchangeRateResult(
      ratesToTwd: ratesToTwd,
      updatedDate: Formatters.toDateKey(DateTime.now()),
      sourceName: 'Open ER-API',
    );
  }

  Future<DailyExchangeRateResult> _fetchFromCurrencyApiFallback() async {
    final response = await _client
        .get(_fallbackUri, headers: const {'Accept': 'application/json'})
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw Exception('Currency API HTTP ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Currency API 回傳格式異常');
    }

    final rawTwd = decoded['twd'];
    if (rawTwd is! Map) {
      throw const FormatException('Currency API 缺少 twd 欄位');
    }

    final ratesToTwd = <String, double>{};
    for (final code in supportedCodes) {
      final perTwd = (rawTwd[code.toLowerCase()] as num?)?.toDouble();
      if (perTwd != null && perTwd > 0) {
        ratesToTwd[code] = _roundRate(1.0 / perTwd);
      }
    }

    if (ratesToTwd.isEmpty) {
      throw const FormatException('Currency API 未包含支援幣別匯率');
    }

    final dateStr = decoded['date']?.toString().trim().isNotEmpty == true
        ? decoded['date'].toString().trim()
        : Formatters.toDateKey(DateTime.now());

    return DailyExchangeRateResult(
      ratesToTwd: ratesToTwd,
      updatedDate: dateStr,
      sourceName: 'Currency API',
    );
  }

  /// 依匯率數值大小保留適當小數位數（例如 KRW/JPY 保留 4 位，USD/EUR 保留 2 位）
  static double _roundRate(double rate) {
    final digits = rate < 1 ? 4 : 2;
    return double.parse(rate.toStringAsFixed(digits));
  }
}
