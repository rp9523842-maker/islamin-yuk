import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const MuslimProApp());

class MuslimProApp extends StatelessWidget {
  const MuslimProApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MuslimPro AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF065F46),
        brightness: Brightness.light,
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  final _pages = const [SholatPage(), QuranPage(), AiIslamPage()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.mosque), label: 'Sholat'),
          NavigationDestination(icon: Icon(Icons.menu_book), label: 'Al-Qur\'an'),
          NavigationDestination(icon: Icon(Icons.auto_awesome), label: 'Tanya AI'),
        ],
      ),
    );
  }
}

class SholatPage extends StatefulWidget {
  const SholatPage({super.key});
  @override
  State<SholatPage> createState() => _SholatPageState();
}

class _SholatPageState extends State<SholatPage> {
  String _city = 'Bandung';
  Map<String, String> _timings = {};
  bool _loading = true;
  int _tasbih = 0;
  int _quoteIdx = 0;
  Timer? _timer;
  String _countdown = '--:--:--';
  String _nextPrayer = '-';
  final Map<String, bool> _alarms = {
    'Fajr': true, 'Dhuhr': true, 'Asr': true, 'Maghrib': true, 'Isha': true,
  };

  static const _names = {
    'Fajr': 'Subuh', 'Dhuhr': 'Dzuhur', 'Asr': 'Ashar', 'Maghrib': 'Maghrib', 'Isha': 'Isya',
  };
  static const _quotes = [
    '“Sholat itu tiang agama. Jaga sholatmu, maka Allah akan jaga urusanmu.”',
    '“Sesibuk apa pun harimu, 5 menit untuk sujud jauh lebih menenangkan daripada 1 jam mengeluh.”',
    '“Amalan yang pertama kali dihisab di hari kiamat adalah sholat.” (HR. Tirmidzi)',
    '“Perbaiki sholatmu, perlahan hidupmu akan ikut membaik.”',
  ];

  @override
  void initState() {
    super.initState();
    _initData();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _updateCountdown());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _initData() async {
    final p = await SharedPreferences.getInstance();
    _city = p.getString('mp_city') ?? 'Bandung';
    _tasbih = p.getInt('mp_tasbih') ?? 0;
    for (final k in _alarms.keys) {
      _alarms[k] = p.getBool('mp_alm_$k') ?? true;
    }
    await _fetchTimings();
  }

  Future<void> _fetchTimings() async {
    setState(() => _loading = true);
    try {
      final url = 'https://api.aladhan.com/v1/timingsByCity?city=${Uri.encodeComponent(_city)}&country=Indonesia&method=20';
      final res = await http.get(Uri.parse(url));
      if (res.statusCode == 200) {
        final t = jsonDecode(res.body)['data']['timings'] as Map<String, dynamic>;
        _timings = {for (final k in _names.keys) k: (t[k] as String).split(' ').first};
        _updateCountdown();
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _updateCountdown() {
    if (_timings.isEmpty) return;
    final now = DateTime.now();
    DateTime? target;
    String nextName = 'Subuh';
    for (final k in _names.keys) {
      final parts = (_timings[k] ?? '00:00').split(':');
      final dt = DateTime(now.year, now.month, now.day, int.parse(parts[0]), int.parse(parts[1]));
      if (dt.isAfter(now)) {
        target = dt;
        nextName = _names[k]!;
        break;
      }
    }
    if (target == null) {
      final parts = (_timings['Fajr'] ?? '04:30').split(':');
      target = DateTime(now.year, now.month, now.day + 1, int.parse(parts[0]), int.parse(parts[1]));
    }
    final diff = target.difference(now);
    String two(int n) => n.toString().padLeft(2, '0');
    if (mounted) {
      setState(() {
        _nextPrayer = nextName;
        _countdown = '${two(diff.inHours)}:${two(diff.inMinutes % 60)}:${two(diff.inSeconds % 60)}';
      });
    }
  }

  Future<void> _changeCity() async {
    final ctrl = TextEditingController(text: _city);
    final c = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pilih Kota'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Nama Kota (Indonesia)', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Simpan')),
        ],
      ),
    );
    if (c != null && c.isNotEmpty) {
      final p = await SharedPreferences.getInstance();
      await p.setString('mp_city', c);
      _city = c;
      await _fetchTimings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('Jadwal Sholat • $_city'),
        actions: [
          IconButton(icon: const Icon(Icons.location_on_outlined), onPressed: _changeCity),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchTimings),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: cs.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Menuju $_nextPrayer', style: TextStyle(color: cs.onPrimaryContainer)),
                      Text(_countdown, style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.bold, color: cs.onPrimaryContainer)),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () => setState(() => _quoteIdx = (_quoteIdx + 1) % _quotes.length),
                        child: Text(_quotes[_quoteIdx], style: TextStyle(fontStyle: FontStyle.italic, color: cs.onPrimaryContainer)),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                ..._names.entries.map((e) {
                  final active = _alarms[e.key] ?? true;
                  return Card(
                    child: ListTile(
                      leading: Icon(active ? Icons.notifications_active : Icons.notifications_off_outlined, color: active ? cs.primary : null),
                      title: Text(e.value, style: const TextStyle(fontWeight: FontWeight.w600)),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(_timings[e.key] ?? '--:--', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(width: 8),
                        Switch(
                          value: active,
                          onChanged: (v) async {
                            setState(() => _alarms[e.key] = v);
                            final p = await SharedPreferences.getInstance();
                            await p.setBool('mp_alm_${e.key}', v);
                          },
                        ),
                      ]),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Tasbih Digital', style: TextStyle(fontWeight: FontWeight.bold)),
                          Text('$_tasbih hitungan', style: Theme.of(context).textTheme.headlineSmall),
                        ]),
                        Row(children: [
                          IconButton(
                            icon: const Icon(Icons.restart_alt),
                            onPressed: () async {
                              setState(() => _tasbih = 0);
                              final p = await SharedPreferences.getInstance();
                              await p.setInt('mp_tasbih', 0);
                            },
                          ),
                          FilledButton(
                            onPressed: () async {
                              HapticFeedback.lightImpact();
                              setState(() => _tasbih++);
                              final p = await SharedPreferences.getInstance();
                              await p.setInt('mp_tasbih', _tasbih);
                            },
                            child: const Text('Dzikir +1'),
                          ),
                        ]),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class QuranPage extends StatefulWidget {
  const QuranPage({super.key});
  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  List<dynamic> _surahs = [];
  bool _loading = true;
  String _lastRead = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    _lastRead = p.getString('mp_last_surah') ?? '';
    try {
      final res = await http.get(Uri.parse('https://equran.id/api/v2/surat'));
      if (res.statusCode == 200) {
        _surahs = jsonDecode(res.body)['data'] as List<dynamic>;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Al-Qur\'an (114 Surah)')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _surahs.isEmpty
              ? Center(child: FilledButton(onPressed: _load, child: const Text('Muat Ulang Al-Qur\'an')))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _surahs.length + (_lastRead.isNotEmpty ? 1 : 0),
                  itemBuilder: (_, idx) {
                    if (_lastRead.isNotEmpty && idx == 0) {
                      return Card(
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        child: ListTile(leading: const Icon(Icons.bookmark), title: Text('Terakhir Dibaca: $_lastRead')),
                      );
                    }
                    final s = _surahs[_lastRead.isNotEmpty ? idx - 1 : idx] as Map<String, dynamic>;
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(child: Text('${s['nomor']}')),
                        title: Text('${s['namaLatin']} (${s['arti']})', style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${s['tempatTurun']} • ${s['jumlahAyat']} Ayat'),
                        trailing: Text('${s['nama']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        onTap: () async {
                          final p = await SharedPreferences.getInstance();
                          await p.setString('mp_last_surah', s['namaLatin']);
                          setState(() => _lastRead = s['namaLatin']);
                          if (context.mounted) {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => SurahDetailPage(nomor: s['nomor'], nama: s['namaLatin'])));
                          }
                        },
                      ),
                    );
                  },
                ),
    );
  }
}

class SurahDetailPage extends StatefulWidget {
  final int nomor;
  final String nama;
  const SurahDetailPage({super.key, required this.nomor, required this.nama});
  @override
  State<SurahDetailPage> createState() => _SurahDetailPageState();
}

class _SurahDetailPageState extends State<SurahDetailPage> {
  List<dynamic> _ayat = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    try {
      final res = await http.get(Uri.parse('https://equran.id/api/v2/surat/${widget.nomor}'));
      if (res.statusCode == 200) {
        _ayat = jsonDecode(res.body)['data']['ayat'] as List<dynamic>;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Surah ${widget.nama}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _ayat.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (_, i) {
                final a = _ayat[i] as Map<String, dynamic>;
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('${a['nomorAyat']}. ${a['teksArab']}', textAlign: TextAlign.right, style: const TextStyle(fontSize: 22, height: 1.8)),
                  const SizedBox(height: 6),
                  Text('${a['teksLatin']}', style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text('${a['teksIndonesia']}'),
                ]);
              },
            ),
    );
  }
}

class AiIslamPage extends StatefulWidget {
  const AiIslamPage({super.key});
  @override
  State<AiIslamPage> createState() => _AiIslamPageState();
}

class _AiIslamPageState extends State<AiIslamPage> {
  final _msgCtrl = TextEditingController();
  final List _chat = [
    {'role': 'ai', 'text': 'Assalamu\'alaikum! Tanya apa saja seputar Islam (niat sholat, doa, fiqih harian, atau motivasi ibadah). Tekan ikon kunci di kanan atas untuk pasang Gemini API Key gratismu.'},
  ];
  String _apiKey = '';
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) => setState(() => _apiKey = p.getString('mp_gemini_key') ?? ''));
  }

  Future<void> _setKey() async {
    final ctrl = TextEditingController(text: _apiKey);
    final k = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Gemini API Key'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Tempel API Key dari aistudio.google.com', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('Simpan')),
        ],
      ),
    );
    if (k != null) {
      final p = await SharedPreferences.getInstance();
      await p.setString('mp_gemini_key', k);
      setState(() => _apiKey = k);
    }
  }

  Future<void> _send() async {
    final q = _msgCtrl.text.trim();
    if (q.isEmpty || _sending) return;
    _msgCtrl.clear();
    setState(() { _chat.add({'role': 'user', 'text': q}); _sending = true; });

    if (_apiKey.isEmpty) {
      setState(() {
        _chat.add({'role': 'ai', 'text': 'API Key belum diisi. Tekan ikon kunci di kanan atas lalu masukkan Gemini API Key gratis dari aistudio.google.com.'});
        _sending = false;
      });
      return;
    }

    try {
      final res = await http.post(
        Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-lite-latest:generateContent'),
headers: {'Content-Type': 'application/json', 'X-goog-api-key': _apiKey},
        body: jsonEncode({
          'contents': [{'parts': [{'text': 'Kamu adalah asisten Islami yang ramah, sopan, dan berhati-hati sesuai Al-Quran dan Sunnah (gunakan bahasa Indonesia yang mudah dipahami). Jawab pertanyaan berikut: $q'}]}],
        }),
      );
      if (res.statusCode == 200) {
        final ans = jsonDecode(res.body)['candidates'][0]['content']['parts'][0]['text'] as String;
        _chat.add({'role': 'ai', 'text': ans.trim()});
      } else {
        _chat.add({'role': 'ai', 'text': 'Gagal memproses (${res.statusCode}). Cek apakah API Key sudah benar.'});
      }
    } catch (_) {
      _chat.add({'role': 'ai', 'text': 'Koneksi gagal. Pastikan internet aktif.'});
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tanya AI Islami'),
        actions: [IconButton(icon: const Icon(Icons.vpn_key), onPressed: _setKey)],
      ),
      body: Column(children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: _chat.length,
            itemBuilder: (_, i) {
              final m = _chat[i];
              final isUser = m['role'] == 'user';
              return Align(
                alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isUser ? Theme.of(context).colorScheme.primaryContainer : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(m['text']!),
                ),
              );
            },
          ),
        ),
        if (_sending) const LinearProgressIndicator(),
        Padding(
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            Expanded(child: TextField(controller: _msgCtrl, decoration: const InputDecoration(hintText: 'Tanya seputar Islam...', border: OutlineInputBorder()))),
            const SizedBox(width: 8),
            IconButton.filled(onPressed: _send, icon: const Icon(Icons.send)),
          ]),
        ),
      ]),
    );
  }
}
