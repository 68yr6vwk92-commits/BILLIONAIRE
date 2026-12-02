import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../data/otcharts_client.dart';

class DataSourceScreen extends StatefulWidget {
  const DataSourceScreen({super.key});
  @override State<DataSourceScreen> createState() => _DataSourceScreenState();
}

class _DataSourceScreenState extends State<DataSourceScreen> {
  static const _storage = FlutterSecureStorage();
  final _keyController = TextEditingController();
  final _client = OtcChartsClient();
  bool _busy = false;
  String _status = 'Not connected';
  int? _pairCount;

  @override
  void initState() { super.initState(); _loadKey(); }
  Future<void> _loadKey() async {
    final key = await _storage.read(key: 'otcharts_api_key');
    if (key != null && mounted) _keyController.text = key;
  }
  Future<void> _saveAndCheck() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) { setState(() => _status = 'Enter your OTCharts key.'); return; }
    setState(() { _busy = true; _status = 'Checking read-only connection…'; _pairCount = null; });
    try {
      final pairs = await _client.fetchOtcSymbols(key);
      await _storage.write(key: 'otcharts_api_key', value: key);
      if (!mounted) return;
      setState(() { _busy = false; _status = 'Connected to OTCharts catalogue. This does not yet enable live alerts.'; _pairCount = pairs.length; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _busy = false; _status = 'Connection failed: $e'; });
    }
  }
  Future<void> _forgetKey() async {
    await _storage.delete(key: 'otcharts_api_key');
    _keyController.clear();
    if (mounted) setState(() { _status = 'API key removed from this device.'; _pairCount = null; });
  }
  @override
  void dispose() { _keyController.dispose(); _client.close(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('DATA SOURCE')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('READ-ONLY MARKET DATA', style: TextStyle(color: Color(0xFFFFD36A), fontWeight: FontWeight.bold, letterSpacing: 1.4)),
      const SizedBox(height: 12),
      const Text('BILLIONAIRE can connect to OTCharts using its own API key. This key is not a Pocket Option password or session token. It is stored in the device secure storage and is never included in the app source code.', style: TextStyle(height: 1.55, color: Color(0xFFB9B1C8))),
      const SizedBox(height: 20),
      TextField(controller: _keyController, obscureText: true, autocorrect: false, enableSuggestions: false, decoration: const InputDecoration(labelText: 'OTCharts API key', hintText: 'otc_live_…', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      FilledButton(onPressed: _busy ? null : _saveAndCheck, child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('SAVE KEY & TEST CONNECTION')),
      TextButton(onPressed: _busy ? null : _forgetKey, child: const Text('Remove saved key')),
      const SizedBox(height: 14),
      Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFF171126), borderRadius: BorderRadius.circular(16)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('CONNECTION STATUS', style: TextStyle(color: Color(0xFFFFD36A), fontWeight: FontWeight.bold)),
        const SizedBox(height: 8), Text(_status, style: const TextStyle(height: 1.4)),
        if (_pairCount != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Catalogue instruments returned: $_pairCount')),
      ])),
      const SizedBox(height: 20),
      const Text('IMPORTANT FREE-TIER LIMITS', style: TextStyle(color: Color(0xFFFFD36A), fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('The provider currently documents its free tier as one selected data book, up to five instruments and 200 requests in the first month, with no live streaming and no payout percentages. Therefore a successful connection alone cannot activate your requested real-time, all-pairs signal system. We will not generate signals from missing or estimated values.', style: TextStyle(color: Color(0xFFB9B1C8), height: 1.55)),
      const SizedBox(height: 12),
      const Text('Never enter your Pocket Option password, SSID, or verification code here.', style: TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.w600)),
    ]),
  );
}
