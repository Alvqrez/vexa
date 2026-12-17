// ignore_for_file: avoid_print
// Compile check for the web HTTP implementation (the full app cannot build
// for web — see docs/architecture/EVOLUTION_PLAN.md, ADR-010):
//   dart compile js tool/web_network_check.dart -o build/web_network_check.js
import 'package:vexa_finance/core/network/http_lite.dart';

Future<void> main() async {
  try {
    final r = await platformHttpGet(
        Uri.parse('https://api.coingecko.com/api/v3/ping'), {'Accept': 'application/json'});
    print('status ${r.status}');
  } on NetworkException catch (e) {
    print('network: ${e.kind}');
  }
}
