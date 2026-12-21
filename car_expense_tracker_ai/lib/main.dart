import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_carplay/flutter_carplay.dart';
import 'package:flutter/foundation.dart';

const types = ['Fuel', 'Toll', 'Service', 'Wash', 'Insurance', 'IRA Connect', 'Accessory', 'Purchase'];
const legacyHead = ['type', 'date', 'amount', 'note', 'odo', 'price', 'tolls', 'due'];
const vehicleHead = [...legacyHead, 'vehicleId', 'vehicleName', 'vehicleType'];
const fuelHead = [...vehicleHead, 'litres', 'fullTank'];
const head = [...fuelHead, 'parts'];
const vehicleTypes = ['Car', 'Bike', 'Scooter', 'Bicycle', 'Other'];
const palettes = {
  'Racing green': Color(0xFF38B879),
  'Electric blue': Color(0xFF3989E8),
  'Sunset orange': Color(0xFFE98238),
  'Track red': Color(0xFFE34A55),
  'Violet': Color(0xFF9661D9),
  'Teal': Color(0xFF28AFA6),
};
const fonts = {
  'Poppins': 'Poppins',
  'Roboto': 'Roboto',
  'Arial': 'Arial',
  'sans-serif': 'System',
  'sans-serif-condensed': 'Condensed',
  'serif': 'Serif',
  'monospace': 'Mono',
  'cursive': 'Cursive',
};
typedef Entry = Map<String, String>;
typedef Vehicle = Map<String, String>;

double num_(Entry e, String k) => double.tryParse(e[k] ?? '') ?? 0;
double fuelLitres(Entry e) => num_(e, 'litres') > 0 ? num_(e, 'litres') : (num_(e, 'price') > 0 ? num_(e, 'amount') / num_(e, 'price') : 0);
String day(DateTime d) => d.toIso8601String().substring(0, 10);

String toCsv(List<Entry> list) => [
      head.join(','),
      ...list.map((e) => head.map((k) => '"${(e[k] ?? '').replaceAll('"', '""')}"').join(','))
    ].join('\n');

List<Entry> fromCsv(String s) {
  final rows = <List<String>>[];
  var row = <String>[];
  var cell = StringBuffer();
  var quoted = false;
  s = '${s.replaceAll('\uFEFF', '').replaceAll('\r', '').trimRight()}\n';
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (c == '"') {
      if (quoted && i + 1 < s.length && s[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = !quoted;
      }
    } else if (!quoted && (c == ',' || c == '\n')) {
      row.add(cell.toString());
      cell = StringBuffer();
      if (c == '\n') {
        rows.add(row);
        row = [];
      }
    } else {
      cell.write(c);
    }
  }
  final header = rows.isEmpty ? '' : rows.first.join(',');
  final List<String>? columns = header == legacyHead.join(',')
      ? legacyHead
      : header == vehicleHead.join(',')
          ? vehicleHead
          : header == fuelHead.join(',')
              ? fuelHead
              : header == head.join(',')
                  ? head
              : null;
  if (columns == null) {
    throw const FormatException('Wrong CSV header');
  }
  return rows.skip(1).map((r) {
    final e = {for (final k in head) k: ''};
    for (var i = 0; i < columns.length && i < r.length; i++) {
      e[columns[i]] = r[i];
    }
    if (e['type']!.isEmpty || DateTime.tryParse(e['date']!) == null || double.tryParse(e['amount']!) == null) {
      throw FormatException('Bad row: ${r.join(',')}');
    }
    return e;
  }).toList();
}

final prefs = ValueNotifier<Map<String, String>>({'theme': 'dark', 'face': 'Poppins', 'size': '1.0', 'themeMigration': '1', 'accent': 'Racing green'});
Future<File> prefsFile() async => File('${(await getApplicationDocumentsDirectory()).path}/prefs.json');

Future<void> setPref(String k, String v) async {
  prefs.value = {...prefs.value, k: v};
  await (await prefsFile()).writeAsString(jsonEncode(prefs.value));
}


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final stored = Map<String, String>.from(jsonDecode(await (await prefsFile()).readAsString()));
    prefs.value = {...prefs.value, ...stored};
    if (!stored.containsKey('themeMigration')) {
      prefs.value = {...prefs.value, 'theme': stored['theme'] == 'system' ? 'dark' : prefs.value['theme']!};
      await (await prefsFile()).writeAsString(jsonEncode(prefs.value));
    }
  } catch (_) {
    // First launch: keep defaults
  }
  runApp(ValueListenableBuilder(
      valueListenable: prefs,
      builder: (_, p, __) {
        ThemeData theme(Brightness b) {
          final dark = b == Brightness.dark;
          final accent = palettes[p['accent']] ?? palettes['Racing green']!;
          final surface = dark ? const Color(0xFF111C16) : Colors.white;
          final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: b)
              .copyWith(
                primary: accent,
                secondary: accent,
                tertiary: accent,
                onPrimary: dark ? const Color(0xFF082015) : Colors.white,
                onSurface: dark ? const Color(0xFFF0F4F1) : const Color(0xFF18251F),
                surface: surface,
              );
          return ThemeData(
              colorScheme: scheme,
              fontFamily: p['face'],
              textTheme: ThemeData(brightness: b).textTheme.apply(
                    bodyColor: dark ? const Color(0xFFF0F4F1) : const Color(0xFF18251F),
                    displayColor: dark ? const Color(0xFFF0F4F1) : const Color(0xFF18251F),
                  ),
              scaffoldBackgroundColor: dark ? const Color(0xFF09120D) : const Color(0xFFF3F5F7),
              cardColor: surface,
              dividerColor: dark ? const Color(0xFF26372F) : const Color(0xFFE2E9E4),
              appBarTheme: AppBarTheme(
                backgroundColor: dark ? const Color(0xFF09120D) : surface,
                foregroundColor: dark ? const Color(0xFFF0F4F1) : const Color(0xFF18251F),
                surfaceTintColor: Colors.transparent,
                centerTitle: false,
              ),
              floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: accent, foregroundColor: dark ? const Color(0xFF082015) : Colors.white),
              chipTheme: ChipThemeData(
                selectedColor: accent.withOpacity(dark ? .28 : .16),
                side: BorderSide(color: dark ? const Color(0xFF33483B) : const Color(0xFFD5DED8)),
                labelStyle: TextStyle(color: dark ? const Color(0xFFF0F4F1) : const Color(0xFF18251F)),
              ),
              filledButtonTheme: FilledButtonThemeData(
                style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: dark ? const Color(0xFF082015) : Colors.white),
              ),
              progressIndicatorTheme: ProgressIndicatorThemeData(color: accent, linearTrackColor: dark ? const Color(0xFF2A3A30) : const Color(0xFFE2E9E4)),
              navigationBarTheme: NavigationBarThemeData(
                backgroundColor: dark ? const Color(0xFF0D1711) : surface,
                indicatorColor: dark ? const Color(0xFF234A35) : const Color(0xFFD8F2E2),
                labelTextStyle: MaterialStateProperty.all(const TextStyle(fontSize: 9, fontWeight: FontWeight.w500)),
              ),
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: dark ? const Color(0xFF17231E) : const Color(0xFFF4F7F5),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ));
        }

        return MaterialApp(
          title: 'Roadwise',
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
          themeMode: ThemeMode.values.byName(p['theme']!),
          builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(double.parse(p['size']!))), child: child!),
          home: const AppSplash(),
        );
      }));
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class AppSplash extends StatefulWidget {
  const AppSplash({super.key});

  @override
  State<AppSplash> createState() => _AppSplashState();
}

class _AppSplashState extends State<AppSplash> with SingleTickerProviderStateMixin {
  bool _openingHome = false;
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Future<void>.delayed(const Duration(milliseconds: 500), () {
          if (mounted) _openHome();
        });
      }
    })
    ..forward();

  void _openHome() {
    if (_openingHome) return;
    _openingHome = true;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const Home()));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = palettes[prefs.value['accent']] ?? palettes['Racing green']!;
    return Scaffold(
      backgroundColor: const Color(0xFFE9ECEB),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Stack(children: [
              Positioned.fill(
                child: Container(
                  color: const Color(0xFFF9FAF9),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.fromLTRB(12, 56, 12, 18),
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (_, __) => Opacity(
                      opacity: 1 - _controller.value * .12,
                      child: Transform.translate(
                        offset: Offset(0, _controller.value * 18),
                        child: Image.asset('assets/tata-altroz.png', fit: BoxFit.contain),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 18,
                left: 22,
                child: Row(children: [
                  Icon(Icons.directions_car_filled_rounded, color: accent, size: 21),
                  const SizedBox(width: 8),
                  Text(
                    'ROADWISE',
                    style: TextStyle(fontFamily: prefs.value['face'], color: const Color(0xFF1E2924), fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 2.4),
                  ),
                ]),
              ),
              Positioned(
                top: 20,
                right: 20,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(.72), borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    'TATA ALTROZ DCT · 2024',
                    style: TextStyle(color: const Color(0xFF3D4943), fontSize: 8, fontWeight: FontWeight.w700, letterSpacing: .7, fontFamily: prefs.value['face']),
                  ),
                ),
              ),
            ]),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
            decoration: const BoxDecoration(
              color: Color(0xFFF4F5F4),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(
                'Welcome to your',
                style: TextStyle(fontFamily: prefs.value['face'], fontSize: 25, height: 1.08, fontWeight: FontWeight.w600, color: const Color(0xFF18231D)),
              ),
              Row(children: [
                Expanded(
                  child: Text(
                    'journey',
                    style: TextStyle(fontFamily: prefs.value['face'], fontSize: 38, height: 1.12, fontWeight: FontWeight.w700, fontStyle: FontStyle.italic, color: const Color(0xFF18231D)),
                  ),
                ),
                Icon(Icons.directions_car_filled_rounded, color: accent, size: 33),
              ]),
              const SizedBox(height: 9),
              Text(
                'Every ride, cost and reminder in one place.',
                style: TextStyle(fontFamily: prefs.value['face'], fontSize: 12, height: 1.45, color: const Color(0xFF69736E)),
              ),
              const SizedBox(height: 22),
              AnimatedBuilder(
                animation: _controller,
                builder: (_, __) {
                  final percent = (_controller.value * 100).round();
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text(
                          'Preparing your dashboard',
                          style: TextStyle(fontFamily: prefs.value['face'], fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF46534C)),
                        ),
                      ),
                      Text(
                        '$percent%',
                        style: TextStyle(fontFamily: prefs.value['face'], fontSize: 11, fontWeight: FontWeight.w700, color: accent),
                      ),
                    ]),
                    const SizedBox(height: 9),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _controller.value,
                        minHeight: 7,
                        backgroundColor: const Color(0xFFDCE3DE),
                        color: accent,
                      ),
                    ),
                  ]);
                },
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _HomeState extends State<Home> {
  List<Entry> items = [];
  List<Vehicle> vehicles = [{'id': 'default', 'name': 'My car', 'type': 'Car'}];
  String selectedVehicleId = 'default';
  int tab = 0;
  String categoryTab = 'Fuel';
  bool ready = false;

  Future<File> get file async => File('${(await getApplicationDocumentsDirectory()).path}/car.csv');
  bool get isDark => Theme.of(context).brightness == Brightness.dark;
  Color get panelColor => isDark ? const Color(0xFF17231E) : Colors.white;
  Color get panelBorder => isDark ? const Color(0xFF26372F) : const Color(0xFFE2E9E4);
  Color get mutedText => isDark ? const Color(0xFFA8B5AD) : const Color(0xFF59665E);
  Color get accentColor => Theme.of(context).colorScheme.primary;
  List<Entry> get currentItems => items.where((e) => e['vehicleId'] == selectedVehicleId).toList();
  Vehicle get currentVehicle => vehicles.firstWhere((v) => v['id'] == selectedVehicleId, orElse: () => vehicles.first);

  Vehicle vehicleFor(String id) => vehicles.firstWhere((v) => v['id'] == id, orElse: () => vehicles.first);

  void tagEntry(Entry entry, Vehicle vehicle) {
    entry['vehicleId'] = vehicle['id']!;
    entry['vehicleName'] = vehicle['name']!;
    entry['vehicleType'] = vehicle['type']!;
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final f = await file;
      if (await f.exists()) items = fromCsv(await f.readAsString());
      final saved = jsonDecode(prefs.value['vehicles'] ?? '[]');
      if (saved is List) {
        vehicles = saved.whereType<Map>().map((v) => Map<String, String>.from(v)).toList();
      }
      if (vehicles.isEmpty) vehicles = [{'id': 'default', 'name': 'My car', 'type': 'Car'}];
      for (final e in items) {
        var id = e['vehicleId'] ?? '';
        if (id.isEmpty) {
          id = 'default';
          e['vehicleId'] = id;
          e['vehicleName'] = 'My car';
          e['vehicleType'] = 'Car';
        }
        if (!vehicles.any((v) => v['id'] == id)) {
          vehicles.add({
            'id': id,
            'name': (e['vehicleName'] ?? '').isEmpty ? 'My vehicle' : e['vehicleName']!,
            'type': (e['vehicleType'] ?? '').isEmpty ? 'Other' : e['vehicleType']!,
          });
        }
        final v = vehicleFor(id);
        e['vehicleName'] = v['name']!;
        e['vehicleType'] = v['type']!;
      }
      selectedVehicleId = prefs.value['vehicle'] ?? vehicles.first['id']!;
      if (!vehicles.any((v) => v['id'] == selectedVehicleId)) selectedVehicleId = vehicles.first['id']!;
      await saveVehicles();
      if (items.isNotEmpty) await save();
      setState(() => ready = true);
    } catch (e) {
      toast('Could not read data: $e');
    }
  }

  Future<void> save() async {
    items.sort((a, b) => b['date']!.compareTo(a['date']!));
    final f = await file;
    final tmp = await File('${f.path}.tmp').writeAsString(toCsv(items), flush: true);
    await tmp.rename(f.path);
    setState(() {});
  }

  Future<void> saveVehicles() async {
    final next = {...prefs.value, 'vehicles': jsonEncode(vehicles), 'vehicle': selectedVehicleId};
    prefs.value = next;
    await (await prefsFile()).writeAsString(jsonEncode(next));
  }

  void toast(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> edit([Entry? old, String? type]) async {
    final result = await Navigator.push<Entry>(context, MaterialPageRoute(builder: (_) => Form_(old ?? (type == null ? null : {'type': type}), cats)));
    if (result == null) return;
    if (old != null) items.remove(old);
    if (result.isNotEmpty) {
      if (old == null) tagEntry(result, currentVehicle);
      items.add(result);
    }
    await save();
  }

  Future<void> addVehicle() async {
    var name = '';
    var type = vehicleTypes.first;
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => StatefulBuilder(
              builder: (c, setDialogState) => AlertDialog(
                title: const Text('Add a vehicle'),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(autofocus: true, decoration: const InputDecoration(labelText: 'Name'), onChanged: (v) => name = v.trim()),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: type,
                    decoration: const InputDecoration(labelText: 'Vehicle type'),
                    items: [for (final t in vehicleTypes) DropdownMenuItem(value: t, child: Text(t))],
                    onChanged: (v) => setDialogState(() => type = v ?? vehicleTypes.first),
                  ),
                ]),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Add')),
                ],
              ),
            ));
    if (ok != true) return;
    if (name.isEmpty) {
      toast('Enter a vehicle name');
      return;
    }
    final vehicle = {'id': DateTime.now().microsecondsSinceEpoch.toString(), 'name': name, 'type': type};
    vehicles.add(vehicle);
    selectedVehicleId = vehicle['id']!;
    await saveVehicles();
    setState(() {});
  }

  Future<void> editVehicle(Vehicle vehicle) async {
    var name = vehicle['name']!;
    var type = vehicle['type']!;
    final controller = TextEditingController(text: name);
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => StatefulBuilder(
              builder: (c, setDialogState) => AlertDialog(
                title: const Text('Edit vehicle'),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(controller: controller, decoration: const InputDecoration(labelText: 'Name'), onChanged: (v) => name = v.trim()),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: type,
                    decoration: const InputDecoration(labelText: 'Vehicle type'),
                    items: [for (final t in vehicleTypes) DropdownMenuItem(value: t, child: Text(t))],
                    onChanged: (v) => setDialogState(() => type = v ?? vehicle['type']!),
                  ),
                ]),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
                ],
              ),
            ));
    controller.dispose();
    if (ok != true) return;
    if (name.isEmpty) {
      toast('Enter a vehicle name');
      return;
    }
    vehicle['name'] = name;
    vehicle['type'] = type;
    for (final e in items.where((e) => e['vehicleId'] == vehicle['id'])) {
      e['vehicleName'] = name;
      e['vehicleType'] = type;
    }
    await saveVehicles();
    await save();
  }

  Widget vehiclePicker() => PopupMenuButton<String>(
        tooltip: 'Switch vehicle',
        onSelected: (id) {
          if (id == '__add_vehicle__') {
            addVehicle();
          } else {
            setState(() => selectedVehicleId = id);
            saveVehicles();
          }
        },
        itemBuilder: (context) => [
          for (final v in vehicles)
            PopupMenuItem(
              value: v['id'],
              child: Row(children: [
                Icon(vehicleIcon(v['type']!), size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(v['name']!)),
                if (v['id'] == selectedVehicleId) const Icon(Icons.check, size: 18),
              ]),
            ),
          const PopupMenuDivider(),
          const PopupMenuItem(
            value: '__add_vehicle__',
            child: Row(children: [Icon(Icons.add), SizedBox(width: 10), Text('Add a vehicle')]),
          ),
        ],
        child: Container(
          constraints: const BoxConstraints(maxWidth: 170),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: const Color(0xFF17261F), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF2C4939))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(vehicleIcon(currentVehicle['type']!), size: 17, color: const Color(0xFF75D9A5)),
            const SizedBox(width: 8),
            Flexible(child: Text(currentVehicle['name']!, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more, size: 18),
          ]),
        ),
      );

  Future<void> backup([List<Entry>? list]) async {
    final path = await FilePicker.saveFile(
        fileName: 'carlog-${day(DateTime.now())}.csv', bytes: Uint8List.fromList(utf8.encode(toCsv(list ?? items))));
    if (path != null) toast('Backup saved');
  }

  Future<void> restore() async {
    try {
      final r = await FilePicker.pickFile();
      if (r == null) return;
      final data = fromCsv(utf8.decode(await r.readAsBytes()));
      for (final e in data) {
        if ((e['vehicleId'] ?? '').isEmpty) {
          tagEntry(e, currentVehicle);
        }
      }
      if (!mounted) return;
      final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
                title: Text('Replace ${items.length} entries with ${data.length}?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                  TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Replace')),
                ],
              ));
      if (ok != true) return;
      for (final e in data) {
        final id = e['vehicleId']!;
        if (!vehicles.any((v) => v['id'] == id)) {
          vehicles.add({
            'id': id,
            'name': (e['vehicleName'] ?? '').isEmpty ? 'My vehicle' : e['vehicleName']!,
            'type': (e['vehicleType'] ?? '').isEmpty ? 'Other' : e['vehicleType']!,
          });
        }
      }
      items = data;
      await saveVehicles();
      await save();
    } catch (e) {
      toast('Restore failed: $e');
    }
  }

  String period = 'Monthly', analyticsPeriod = 'Yearly', filter = 'All';
  DateTime anchor = DateTime.now();
  DateTime analyticsAnchor = DateTime.now();
  bool withBuy = false;

  List<String> get cats => ({...types, ...currentItems.map((e) => e['type']!)}..remove('Odometer')).toList();
  double sum(Iterable<Entry> l) => l.fold(0, (a, e) => a + num_(e, 'amount'));
  String rs(double v) => '₹${v.round()}';
  Iterable<Entry> between(Iterable<Entry> l, DateTime from, DateTime to) => l.where((e) {
        final d = DateTime.parse(e['date']!);
        return !d.isBefore(from) && d.isBefore(to);
      });

  DateTime start(int step) {
    final a = anchor;
    if (period == 'Daily') return DateTime(a.year, a.month, a.day + step);
    if (period == 'Weekly') return DateTime(a.year, a.month, a.day - a.weekday + 1 + 7 * step);
    if (period == 'Yearly') return DateTime(a.year + step);
    return DateTime(a.year, a.month + step);
  }

  DateTime analyticsStart(int step) {
    final a = analyticsAnchor;
    if (analyticsPeriod == 'Daily') return DateTime(a.year, a.month, a.day + step);
    if (analyticsPeriod == 'Weekly') return DateTime(a.year, a.month, a.day - a.weekday + 1 + 7 * step);
    if (analyticsPeriod == 'Yearly') return DateTime(a.year + step);
    return DateTime(a.year, a.month + step);
  }

  List<Entry> get dueEntries => currentItems.where((e) => DateTime.tryParse(e['due'] ?? '') != null).toList()
    ..sort((a, b) => a['due']!.compareTo(b['due']!));

  Entry? get lastFullTank {
    final fullTanks = currentItems.where((e) => e['type'] == 'Fuel' && e['fullTank'] == 'true' && num_(e, 'odo') > 0).toList()
      ..sort((a, b) => b['date']!.compareTo(a['date']!));
    return fullTanks.isEmpty ? null : fullTanks.first;
  }

  void openCategory(String type) => setState(() {
        categoryTab = type;
        tab = 1;
      });

  Future<void> pickPhoto() async {
    try {
      final r = await FilePicker.pickFile();
      if (r == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final f = await File('${dir.path}/car-${DateTime.now().millisecondsSinceEpoch}.img').writeAsBytes(await r.readAsBytes());
      await setPref('photo-$selectedVehicleId', f.path);
      setState(() {});
    } catch (e) {
      toast('Could not add photo: $e');
    }
  }

  Widget categoryPage() {
    final t = categoryTab;
    final list = currentItems.where((e) => e['type'] == t).toList();
    final total = sum(list);
    final litres = list.fold<double>(0, (a, e) => a + fuelLitres(e));
    final averagePrice = litres > 0 ? total / litres : 0.0;
    Widget kpi(String label, String value, IconData icon) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: panelColor, borderRadius: BorderRadius.circular(15), border: Border.all(color: panelBorder)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 17, color: accentColor),
              const SizedBox(height: 8),
              FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: mutedText)),
            ]),
          ),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final type in types)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: ChoiceChip(
                avatar: Icon(iconOf(type), size: 16, color: type == t ? Theme.of(context).colorScheme.onPrimary : colorOf(type)),
                label: Text(type),
                selected: type == t,
                onSelected: (_) => setState(() => categoryTab = type),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 10),
      Text(t, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
      Text('Read-only activity for ${currentVehicle['name']}', style: TextStyle(fontSize: 11, color: mutedText)),
      const SizedBox(height: 14),
      Row(children: [
        kpi('Entries', '${list.length}', Icons.receipt_long_outlined),
        const SizedBox(width: 8),
        kpi('Total spend', rs(total), Icons.currency_rupee),
        const SizedBox(width: 8),
        kpi(t == 'Fuel' ? 'Fuel added' : 'Avg. entry', t == 'Fuel' ? '${litres.toStringAsFixed(1)} L' : (list.isEmpty ? '—' : rs(total / list.length)), t == 'Fuel' ? Icons.opacity_outlined : Icons.insights_outlined),
      ]),
      if (t == 'Fuel' && litres > 0) ...[
        const SizedBox(height: 8),
        card(Row(children: [
          const Icon(Icons.local_gas_station_outlined, color: Color(0xFF78D9A5)),
          const SizedBox(width: 10),
          const Expanded(child: Text('Average fuel price')),
          Text('₹${averagePrice.toStringAsFixed(2)}/L', style: const TextStyle(fontWeight: FontWeight.w700)),
        ])),
      ],
      const SizedBox(height: 14),
      if (list.isEmpty)
        card(Text('No $t entries yet. Add entries from the Expenses tab.', style: TextStyle(color: mutedText)))
      else
        for (final e in list)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(color: panelColor, borderRadius: BorderRadius.circular(15), border: Border.all(color: panelBorder)),
            child: t == 'Service' && (e['parts'] ?? '').trim().isNotEmpty
                ? ExpansionTile(
                    leading: CircleAvatar(backgroundColor: panelBorder, child: Icon(iconOf(t), color: colorOf(t), size: 18)),
                    title: Text((e['note'] ?? '').isEmpty ? 'Service' : e['note']!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: Text('${e['date']}  ·  ₹${e['amount']}', style: TextStyle(fontSize: 10, color: mutedText)),
                    children: [
                      for (final part in e['parts']!.split(',').map((p) => p.trim()).where((p) => p.isNotEmpty))
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.build_circle_outlined, size: 18),
                          title: Text(part, style: const TextStyle(fontSize: 12)),
                        ),
                    ],
                  )
                : ListTile(
                    leading: CircleAvatar(backgroundColor: panelBorder, child: Icon(iconOf(t), color: colorOf(t), size: 18)),
                    title: Text((e['note'] ?? '').isEmpty ? t : e['note']!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: Text([
                      e['date']!,
                      if (fuelLitres(e) > 0) '${fuelLitres(e).toStringAsFixed(1)} L',
                      if ((e['odo'] ?? '').isNotEmpty) '${e['odo']} km',
                      if ((e['price'] ?? '').isNotEmpty) '₹${e['price']}/L',
                      if ((e['tolls'] ?? '').isNotEmpty) '${e['tolls']} tolls',
                      if ((e['due'] ?? '').isNotEmpty) 'Due ${e['due']}',
                    ].join('  ·  '), style: TextStyle(fontSize: 10, color: mutedText)),
                    trailing: Text('₹${e['amount']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
          ),
    ]);
  }

  Widget legacyHome() {
    final now = DateTime.now();
    final yearEntries = currentItems.where((e) => e['date']!.startsWith('${now.year}')).toList();
    final fuel = currentItems.where((e) => e['type'] == 'Fuel').toList();
    final litres = fuel.fold<double>(0, (a, e) => a + fuelLitres(e));
    final months = List<double>.generate(12, (i) {
      final month = '${now.year}-${(i + 1).toString().padLeft(2, '0')}';
      return sum(yearEntries.where((e) => e['date']!.startsWith(month)));
    });
    final maxMonth = months.fold<double>(1, (a, b) => b > a ? b : a);
    Widget stat(String label, String value, IconData icon) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFF17231E), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF26372F))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 17, color: const Color(0xFF77D9A5)),
              const SizedBox(height: 10),
              Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFFA8B5AD))),
            ]),
          ),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 100), children: [
      Text('Know what your ${currentVehicle['type']!.toLowerCase()} costs', style: const TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w700)),
      const SizedBox(height: 5),
      const Text('Your costs, fuel and maintenance in one place', style: TextStyle(fontSize: 11, color: Color(0xFFA8B5AD))),
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF0F6743), Color(0xFF153C2C)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF26714D)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('YEARLY SPEND', style: TextStyle(fontSize: 10, letterSpacing: 1.1, color: Color(0xFFC0EAD2), fontWeight: FontWeight.w600))),
            Text('${now.year}', style: const TextStyle(fontSize: 10, color: Color(0xFFC0EAD2))),
          ]),
          const SizedBox(height: 4),
          Text(rs(sum(yearEntries)), style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w700)),
          Text('${fuel.length} fill-ups  ·  ${litres.toStringAsFixed(1)} L logged', style: const TextStyle(fontSize: 11, color: Color(0xFFC0EAD2))),
          const SizedBox(height: 17),
          SizedBox(
            height: 58,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < months.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            height: (43 * months[i] / maxMonth).clamp(3, 43).toDouble(),
                            decoration: BoxDecoration(color: i == now.month - 1 ? const Color(0xFF8DE1B3) : const Color(0xFF52B985).withOpacity(.65), borderRadius: BorderRadius.circular(3)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'][i], style: const TextStyle(fontSize: 8, color: Color(0xFFC0EAD2))),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: editDrive,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFF17231E), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF26372F))),
          child: Row(children: [
            InkWell(
              onTap: pickPhoto,
              child: CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFF25382E),
                backgroundImage: (prefs.value['photo-$selectedVehicleId'] ?? prefs.value['photo']) == null
                    ? null
                    : FileImage(File(prefs.value['photo-$selectedVehicleId'] ?? prefs.value['photo']!)),
                child: (prefs.value['photo-$selectedVehicleId'] ?? prefs.value['photo']) == null
                    ? Icon(vehicleIcon(currentVehicle['type']!), color: const Color(0xFF7CD9A5))
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(currentVehicle['name']!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              Text('${currentVehicle['type']}  ·  ${lastOdo == null ? 'Add odometer' : '${num_(lastOdo!, 'odo').round()} km'}', style: const TextStyle(fontSize: 10, color: Color(0xFFA8B5AD))),
              if (rangeLeft.isNotEmpty) Text('Range left  $rangeLeft km', style: const TextStyle(fontSize: 9, color: Color(0xFFA8B5AD))),
            ])),
            Text('Economy  ${economy()}', style: const TextStyle(fontSize: 10, color: Color(0xFF9BE3BA))),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 18, color: Color(0xFFA8B5AD)),
          ]),
        ),
      ),
      const SizedBox(height: 14),
      Row(children: [
        stat('Fuel-ups', '${fuel.length}', Icons.local_gas_station_outlined),
        const SizedBox(width: 8),
        stat('Fuel used', '${litres.toStringAsFixed(1)} L', Icons.opacity_outlined),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        stat('Avg. price', litres > 0 ? '₹${(sum(fuel) / litres).toStringAsFixed(2)}/L' : '—', Icons.currency_rupee),
        const SizedBox(width: 8),
        stat('Cost / km', perKm(), Icons.route_outlined),
      ]),
      const SizedBox(height: 14),
      FilledButton.icon(
        onPressed: ready ? () => edit(null, 'Fuel') : null,
        icon: const Icon(Icons.add),
        label: const Text('Log a fill-up'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: const Color(0xFF55C88A), foregroundColor: const Color(0xFF082015), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      ),
      const SizedBox(height: 8),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 6,
        children: [
          for (final t in ['Service', 'Toll', 'Wash', 'Insurance'])
            ActionChip(
              avatar: Icon(iconOf(t), size: 15, color: colorOf(t)),
              label: Text(t, style: const TextStyle(fontSize: 10)),
              onPressed: ready ? () => edit(null, t) : null,
            ),
        ],
      ),
    ]);
  }

  Widget section(String s) => Padding(padding: const EdgeInsets.fromLTRB(20, 24, 20, 4), child: Text(s, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)));

  Widget home() {
    final onAccent = accentColor.computeLuminance() > .4 ? Colors.black : Colors.white;
    final allTime = period == 'All time';
    final from = start(0);
    final to = period == 'Yearly' ? DateTime(from.year + 1) : start(1);
    final shown = allTime ? currentItems : between(currentItems, from, to).toList();
    final now = DateTime.now();
    final yearEntries = currentItems.where((e) => e['date']!.startsWith('${now.year}')).toList();
    final years = currentItems.map((e) => int.parse(e['date']!.substring(0, 4))).toList();
    final earliestYear = years.isEmpty ? now.year : years.reduce((a, b) => a < b ? a : b);
    final latestYear = years.isEmpty ? now.year : (years.reduce((a, b) => a > b ? a : b) > now.year ? years.reduce((a, b) => a > b ? a : b) : now.year);
    final fuel = shown.where((e) => e['type'] == 'Fuel').toList();
    final litres = fuel.fold<double>(0, (a, e) => a + fuelLitres(e));
    final chartCount = allTime
        ? (latestYear - earliestYear + 1).clamp(1, 8)
        : period == 'Daily'
            ? 1
            : period == 'Weekly'
                ? 7
                : period == 'Yearly'
                    ? 12
                    : ((to.difference(from).inDays + 6) ~/ 7);
    final bars = <MapEntry<String, double>>[];
    for (var i = 0; i < chartCount; i++) {
      late DateTime a;
      late DateTime b;
      late String label;
      if (allTime) {
        final firstYear = latestYear - chartCount + 1;
        a = DateTime(firstYear + i);
        b = DateTime(firstYear + i + 1);
        label = '${firstYear + i}';
      } else if (period == 'Yearly') {
        a = DateTime(from.year, i + 1);
        b = DateTime(from.year, i + 2);
        label = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][i];
      } else {
        a = period == 'Daily' ? from : period == 'Weekly' ? from.add(Duration(days: i)) : from.add(Duration(days: i * 7));
        b = period == 'Daily' ? to : period == 'Weekly' ? a.add(const Duration(days: 1)) : a.add(const Duration(days: 7));
        if (b.isAfter(to)) b = to;
        label = period == 'Daily' ? 'Day' : period == 'Weekly' ? ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][i] : 'W${i + 1}';
      }
      bars.add(MapEntry(label, sum(between(currentItems, a, b))));
    }
    final maxBar = bars.fold<double>(1, (m, b) => b.value > m ? b.value : m);
    final title = allTime
        ? 'All time'
        : period == 'Daily'
        ? '${from.day}/${from.month}/${from.year}'
        : period == 'Weekly'
            ? 'Week of ${from.day}/${from.month}/${from.year}'
            : period == 'Yearly'
                ? '${from.year}'
                : '${['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][from.month - 1]} ${from.year}';
    Widget kpi(String label, String value, IconData icon) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: panelColor, borderRadius: BorderRadius.circular(15), border: Border.all(color: panelBorder)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 17, color: accentColor),
              const SizedBox(height: 8),
              FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              Text(label, style: TextStyle(fontSize: 10, color: mutedText)),
            ]),
          ),
        );
    Widget quickAction(String type) => Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: type == 'Wash' ? 0 : 8),
            child: InkWell(
              onTap: () => openCategory(type),
              borderRadius: BorderRadius.circular(15),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                decoration: BoxDecoration(color: panelColor, borderRadius: BorderRadius.circular(15), border: Border.all(color: panelBorder)),
                child: Column(children: [
                  Icon(iconOf(type), size: 21, color: colorOf(type)),
                  const SizedBox(height: 5),
                  Text(type, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
      Text('Know what your ${currentVehicle['type']!.toLowerCase()} costs', style: const TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w700)),
      const SizedBox(height: 5),
      Text('${currentVehicle['name']}  ·  Track every cost in one place', style: TextStyle(fontSize: 11, color: mutedText)),
      const SizedBox(height: 14),
      InkWell(
        onTap: editDrive,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: panelColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accentColor.withOpacity(.55), width: 1.4),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(vehicleIcon(currentVehicle['type']!), color: accentColor, size: 25),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  lastOdo == null ? 'Set odometer' : 'ODO  ${num_(lastOdo!, 'odo').round()} km',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: editDrive,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Update'),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('RANGE LEFT', style: TextStyle(fontSize: 9, letterSpacing: .7, color: mutedText)),
                  const SizedBox(height: 3),
                  Text(rangeLeft.isEmpty ? 'Not set' : '$rangeLeft km', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                ]),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('AVG. ECONOMY', style: TextStyle(fontSize: 9, letterSpacing: .7, color: mutedText)),
                  const SizedBox(height: 3),
                  Text(economy(), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: accentColor)),
                ]),
              ),
            ]),
            if (rangeProgress != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: rangeProgress,
                  minHeight: 8,
                  backgroundColor: panelBorder,
                  color: accentColor,
                ),
              ),
              const SizedBox(height: 5),
              Text('Estimated range remaining', style: TextStyle(fontSize: 10, color: mutedText)),
            ],
          ]),
        ),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [accentColor.withOpacity(.9), accentColor.withOpacity(.58)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(19),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'Daily', label: Text('Day', softWrap: false)),
                ButtonSegment(value: 'Weekly', label: Text('Week', softWrap: false)),
                ButtonSegment(value: 'Monthly', label: Text('Month', softWrap: false)),
                ButtonSegment(value: 'Yearly', label: Text('Year', softWrap: false)),
                ButtonSegment(value: 'All time', label: Text('All', softWrap: false)),
              ],
              selected: {period},
              onSelectionChanged: (value) => setState(() {
                period = value.first;
                anchor = DateTime.now();
              }),
              style: SegmentedButton.styleFrom(
                foregroundColor: onAccent,
                selectedForegroundColor: const Color(0xFF082015),
                selectedBackgroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            IconButton(onPressed: allTime ? null : () => setState(() => anchor = start(-1)), icon: const Icon(Icons.chevron_left, color: Colors.white)),
            Expanded(child: Center(child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)))),
            IconButton(
              onPressed: allTime || to.isAfter(DateTime.now()) ? null : () => setState(() => anchor = start(1)),
              icon: const Icon(Icons.chevron_right, color: Colors.white),
            ),
          ]),
          Text(rs(sum(shown)), style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w700, color: Colors.white)),
          Text('Total expenses  ·  ${shown.length} entries', style: const TextStyle(fontSize: 11, color: Colors.white70)),
          const SizedBox(height: 12),
          SizedBox(
            height: 86,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final (i, bar) in bars.indexed)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            height: (56 * bar.value / maxBar).clamp(4, 56).toDouble(),
                            decoration: BoxDecoration(color: Colors.white.withOpacity(i == bars.length - 1 ? .95 : .55), borderRadius: BorderRadius.circular(5)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(bar.key, style: const TextStyle(fontSize: 9, color: Colors.white)),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        kpi('Fuel spend', rs(sum(fuel)), Icons.local_gas_station_outlined),
        const SizedBox(width: 8),
        kpi('Fuel volume', '${litres.toStringAsFixed(1)} L', Icons.opacity_outlined),
        const SizedBox(width: 8),
        kpi('Avg. price', litres > 0 ? '₹${(sum(fuel) / litres).toStringAsFixed(1)}' : '—', Icons.currency_rupee),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        kpi('Year to date', rs(sum(yearEntries)), Icons.calendar_month_outlined),
        const SizedBox(width: 8),
        kpi('All-time spend', rs(sum(currentItems)), Icons.all_inclusive_rounded),
        const SizedBox(width: 8),
        kpi('Avg. economy', economy(), Icons.speed_outlined),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        kpi('Cost / km', perKm(), Icons.route_outlined),
        const SizedBox(width: 8),
        kpi('Entries', '${currentItems.where((e) => e['type'] != 'Odometer').length}', Icons.receipt_long_outlined),
        const SizedBox(width: 8),
        kpi('Distance', lastOdo == null ? '—' : '${num_(lastOdo!, 'odo').round()} km', Icons.speed_rounded),
      ]),
      const SizedBox(height: 14),
      Text('Quick categories', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Row(children: [for (final type in ['Fuel', 'Service', 'Toll', 'Wash']) quickAction(type)]),
      const Padding(
        padding: EdgeInsets.only(top: 22, bottom: 4),
        child: Text('Reminders', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      ),
      if (dueEntries.isEmpty)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: panelColor, borderRadius: BorderRadius.circular(15), border: Border.all(color: panelBorder)),
          child: Text('No reminders set. Add a due date to a service or insurance expense.', style: TextStyle(color: mutedText, fontSize: 12)),
        )
      else
        for (final entry in dueEntries.take(3))
          Builder(builder: (_) {
            final due = DateTime.parse(entry['due']!);
            final today = DateTime.now();
            final days = DateTime(due.year, due.month, due.day).difference(DateTime(today.year, today.month, today.day)).inDays;
            final overdue = days < 0;
            final urgent = days >= 0 && days <= 7;
            final statusColor = overdue
                ? const Color(0xFFE45B55)
                : urgent
                    ? const Color(0xFFE99A35)
                    : accentColor;
            final status = overdue
                ? 'Overdue by ${-days} ${days == -1 ? 'day' : 'days'}'
                : days == 0
                    ? 'Due today'
                    : 'Due in $days ${days == 1 ? 'day' : 'days'}';
            return Container(
              margin: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: panelColor,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: statusColor.withOpacity(.5)),
              ),
              child: ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                leading: CircleAvatar(
                  radius: 19,
                  backgroundColor: statusColor.withOpacity(.14),
                  child: Icon(
                    overdue ? Icons.warning_amber_rounded : urgent ? Icons.event_busy_rounded : Icons.notifications_active_outlined,
                    color: statusColor,
                    size: 20,
                  ),
                ),
                title: Text((entry['note'] ?? '').isEmpty ? entry['type']! : entry['note']!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                subtitle: Text('${entry['type']}  ·  Due ${entry['due']}', style: TextStyle(fontSize: 10, color: mutedText)),
                trailing: Container(
                  constraints: const BoxConstraints(maxWidth: 118),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(color: statusColor.withOpacity(.14), borderRadius: BorderRadius.circular(20)),
                  child: Text(status, textAlign: TextAlign.center, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: statusColor)),
                ),
              ),
            );
          }),
      const SizedBox(height: 16),
    ]);
  }

  Widget card(Widget child) => Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: panelColor, borderRadius: BorderRadius.circular(18), border: Border.all(color: panelBorder)),
        child: child,
      );

  Entry? get lastOdo {
    Entry? best;
    for (final e in currentItems) {
      if (num_(e, 'odo') > (best == null ? 0 : num_(best, 'odo'))) best = e;
    }
    return best;
  }

  // Lifetime figures use only entries up to the latest odometer reading.
  String economy() {
    final o = lastOdo;
    if (o == null) return '-';
    final litres = currentItems.where((e) => e['type'] == 'Fuel' && e['date']!.compareTo(o['date']!) <= 0).fold<double>(0, (a, e) => a + fuelLitres(e));
    final extra = o['type'] == 'Odometer' ? (double.tryParse(rangeLeft) ?? 0) : 0;
    return litres > 0 ? '${((num_(o, 'odo') + extra) / litres).toStringAsFixed(1)} km/L' : '-';
  }

  String perKm() {
    final o = lastOdo;
    if (o == null || num_(o, 'odo') <= 0) return '-';
    final spent = sum(currentItems.where((e) => e['type'] != 'Purchase' && e['type'] != 'Accessory' && e['date']!.compareTo(o['date']!) <= 0));
    return '₹${(spent / num_(o, 'odo')).toStringAsFixed(1)}';
  }

  // Estimated odometer on a date: straight line between known readings, starting at 0 on purchase day
  double kmAt(DateTime d) {
    var date = DateTime(2024, 12, 18);
    var km = 0.0;
    final points = currentItems.where((e) => num_(e, 'odo') > 0).toList()..sort((a, b) => a['date']!.compareTo(b['date']!));
    for (final p in points) {
      final pd = DateTime.parse(p['date']!);
      final pk = num_(p, 'odo');
      if (pk < km) continue;
      if (!d.isAfter(pd)) {
        final span = pd.difference(date).inHours;
        return span <= 0 || d.isBefore(date) ? km : km + (pk - km) * d.difference(date).inHours / span;
      }
      date = pd;
      km = pk;
    }
    return km;
  }

  String get rangeLeft {
    final r = currentItems.where((e) => e['type'] == 'Odometer' && (e['note'] ?? '').startsWith('Range ')).toList()..sort((a, b) => num_(b, 'odo').compareTo(num_(a, 'odo')));
    return r.isEmpty ? '' : r.first['note']!.substring(6);
  }

  double? get rangeProgress {
    final latest = lastOdo;
    final fill = lastFullTank;
    final remaining = double.tryParse(rangeLeft);
    if (latest == null || fill == null || remaining == null || remaining < 0) return null;
    final driven = num_(latest, 'odo') - num_(fill, 'odo');
    final totalEstimate = remaining + (driven > 0 ? driven : 0);
    return totalEstimate <= 0 ? null : (remaining / totalEstimate).clamp(0, 1).toDouble();
  }

  Future<void> editDrive() async {
    final current = lastOdo == null ? 0 : num_(lastOdo!, 'odo').round();
    var km = '$current', range = rangeLeft;
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Update after driving'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(initialValue: km, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Odometer (km driven)'), onChanged: (v) => km = v.trim()),
                TextFormField(initialValue: range, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Range left (km)'), onChanged: (v) => range = v.trim()),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
              ],
            ));
    if (ok != true) return;
    final value = int.tryParse(km);
    if (value == null || value < current) {
      toast('Odometer must be $current or more');
      return;
    }
    final today = day(DateTime.now());
    items.removeWhere((e) => e['vehicleId'] == selectedVehicleId && e['type'] == 'Odometer' && e['date'] == today);
    final entry = {'type': 'Odometer', 'date': today, 'amount': '0', 'odo': '$value', 'note': int.tryParse(range) == null ? '' : 'Range $range'};
    tagEntry(entry, currentVehicle);
    items.add(entry);
    await save();
  }

  Widget summary(List<Entry> shown, DateTime? from) {
    final fuel = shown.where((e) => e['type'] == 'Fuel');
    final litres = fuel.fold<double>(0, (a, e) => a + fuelLitres(e));
    final now = DateTime.now();
    var end = from == null ? now : start(1);
    if (end.isAfter(now)) end = now;
    final km = from != null && from.isAfter(now) ? 0.0 : kmAt(end) - (from == null ? 0.0 : kmAt(from));
    Widget stat(IconData i, String v, String l) => Expanded(
            child: Column(children: [
          Icon(i, size: 28),
          const SizedBox(height: 8),
          FittedBox(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600))),
          Text(l, style: const TextStyle(fontSize: 11, color: Colors.white70)),
        ]));
    return card(Column(children: [
      Row(children: [stat(Icons.currency_rupee, rs(sum(shown)), 'Spent'), stat(Icons.route_outlined, km > 0 ? '${km.round()} km' : '-', 'Distance (est.)'), stat(Icons.receipt_long_outlined, '${shown.where((e) => e['type'] != 'Odometer').length}', 'Entries')]),
      const SizedBox(height: 24),
      Row(children: [
        stat(Icons.local_gas_station_outlined, '${litres.round()} L', 'Fuel filled'),
        stat(Icons.sell_outlined, litres > 0 ? '₹${(sum(fuel) / litres).toStringAsFixed(1)}' : '-', 'Avg price'),
        stat(Icons.speed_outlined, economy(), 'Lifetime economy'),
      ]),
    ]));
  }

  Future<void> importMerge() async {
    try {
      final r = await FilePicker.pickFile();
      if (r == null) return;
      final seen = items.map((e) => toCsv([e])).toSet();
      final incoming = fromCsv(utf8.decode(await r.readAsBytes()));
      for (final e in incoming) {
        if ((e['vehicleId'] ?? '').isEmpty) tagEntry(e, currentVehicle);
        final id = e['vehicleId']!;
        if (!vehicles.any((v) => v['id'] == id)) {
          vehicles.add({'id': id, 'name': e['vehicleName'] ?? 'My vehicle', 'type': e['vehicleType'] ?? 'Other'});
        }
      }
      final fresh = incoming.where((e) => !seen.contains(toCsv([e]))).toList();
      items.addAll(fresh);
      await saveVehicles();
      await save();
      toast('Imported ${fresh.length} new entries');
    } catch (e) {
      toast('Import failed: $e');
    }
  }

  Widget head_(String s) => Padding(padding: const EdgeInsets.fromLTRB(20, 24, 20, 8), child: Text(s, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)));

  Widget action(IconData i, String t, String sub, VoidCallback f) => ListTile(leading: Icon(i), title: Text(t), subtitle: Text(sub), onTap: ready ? f : null);

  Widget settings() => ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        head_('Vehicles'),
        for (final v in vehicles)
          ListTile(
            leading: CircleAvatar(backgroundColor: const Color(0xFF25382E), child: Icon(vehicleIcon(v['type']!), color: const Color(0xFF78D9A5))),
            title: Text(v['name']!),
            subtitle: Text(v['type']!),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (v['id'] == selectedVehicleId) const Icon(Icons.check_circle, color: Color(0xFF78D9A5)),
              IconButton(tooltip: 'Edit ${v['name']}', onPressed: () => editVehicle(v), icon: const Icon(Icons.edit_outlined)),
            ]),
            onTap: () async {
              setState(() => selectedVehicleId = v['id']!);
              await saveVehicles();
            },
          ),
        action(Icons.add, 'Add a vehicle', 'Track a car, bike, scooter or bicycle', addVehicle),
        head_('Appearance'),
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<String>(segments: const [
              ButtonSegment(value: 'system', label: Text('Auto'), icon: Icon(Icons.brightness_auto_rounded)),
              ButtonSegment(value: 'light', label: Text('Light'), icon: Icon(Icons.light_mode_rounded)),
              ButtonSegment(value: 'dark', label: Text('Dark'), icon: Icon(Icons.dark_mode_rounded)),
            ], selected: {prefs.value['theme']!}, onSelectionChanged: (s) => setPref('theme', s.first))),
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: const Text('Accent colour'),
          subtitle: Text(prefs.value['accent'] ?? 'Racing green'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 10,
            children: [
              for (final entry in palettes.entries)
                Tooltip(
                  message: entry.key,
                  child: ChoiceChip(
                    label: Text(entry.key),
                    avatar: CircleAvatar(backgroundColor: entry.value, radius: 8),
                    selected: prefs.value['accent'] == entry.key,
                    onSelected: (_) => setPref('accent', entry.key),
                  ),
                ),
            ],
          ),
        ),
        ListTile(
            leading: const Icon(Icons.font_download_outlined),
            title: const Text('Font'),
            trailing: DropdownButton<String>(
                value: prefs.value['face'],
                items: [for (final f in fonts.entries) DropdownMenuItem(value: f.key, child: Text(f.value, style: TextStyle(fontFamily: f.key)))],
                onChanged: (v) => setPref('face', v!))),
        ListTile(
            leading: const Icon(Icons.format_size_rounded),
            title: const Text('Text size'),
            trailing: DropdownButton<String>(
                value: prefs.value['size'],
                items: const [DropdownMenuItem(value: '0.9', child: Text('Small')), DropdownMenuItem(value: '1.0', child: Text('Normal')), DropdownMenuItem(value: '1.15', child: Text('Large'))],
                onChanged: (v) => setPref('size', v!))),
        head_('Data'),
        action(Icons.cloud_upload_outlined, 'Backup', 'Save a CSV to Drive or phone', backup),
        action(Icons.settings_backup_restore_rounded, 'Restore', 'Replace all entries from a backup', restore),
        action(Icons.file_download_outlined, 'Import', 'Add new entries from a CSV', importMerge),
        action(Icons.file_upload_outlined, 'Export category', 'Saves the category selected in History', () => backup(currentItems.where((e) => filter == 'All' || e['type'] == filter).toList())),
        head_('About'),
        const ListTile(leading: Icon(Icons.info_outline_rounded), title: Text('Roadwise'), subtitle: Text('Version 6.0.0')),
      ]);

  Widget legacyDashboard() {
    final running = currentItems.where((e) => e['type'] != 'Purchase' && e['type'] != 'Accessory').toList();
    final base = withBuy ? currentItems : running;
    final all = period == 'All';
    final shown = all ? base : between(base, start(0), start(1)).toList();
    final byType = {for (final t in cats) t: sum(shown.where((e) => e['type'] == t))}..removeWhere((_, v) => v <= 0);

    final bars = <String, double>{};
    if (all) {
      for (final y in (base.map((e) => e['date']!.substring(0, 4)).toSet().toList()..sort())) {
        bars[y] = sum(base.where((e) => e['date']!.startsWith(y)));
      }
    } else {
      final from = start(0);
      final count = period == 'Week' ? 7 : period == 'Year' ? 12 : 5;
      for (var i = 0; i < count; i++) {
        var a = DateTime(from.year, from.month + i), b = DateTime(from.year, from.month + i + 1);
        var label = 'JFMAMJJASOND'[i % 12] + ' ' * i; // trailing spaces keep keys unique
        if (period != 'Year') {
          final size = period == 'Week' ? 1 : 7;
          a = DateTime(from.year, from.month, from.day + i * size);
          b = DateTime(from.year, from.month, from.day + (i + 1) * size);
          if (period == 'Month' && b.isAfter(start(1))) b = start(1);
          label = period == 'Week' ? ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'][i] : 'W${i + 1}';
        }
        bars[label] = sum(between(base, a, b));
      }
    }
    final top = bars.values.fold<double>(1, (a, v) => v > a ? v : a);

    final from = all ? '' : day(start(0));
    final heading = all ? 'All time' : period == 'Year' ? from.substring(0, 4) : period == 'Month' ? '${['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][start(0).month - 1]}, ${start(0).year}' : 'Week of $from';

    return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
      Center(
          child: SegmentedButton<String>(
              segments: [for (final p in ['Week', 'Month', 'Year', 'All']) ButtonSegment(value: p, label: Text(p))],
              selected: {period},
              onSelectionChanged: (s) => setState(() {
                    period = s.first;
                    anchor = DateTime.now();
                  }))),
      if (!all)
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(tooltip: 'Previous', icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => anchor = start(-1))),
          Text(heading),
          IconButton(tooltip: 'Next', icon: const Icon(Icons.chevron_right), onPressed: () => setState(() => anchor = start(1))),
        ]),
      SwitchListTile(title: const Text('Include purchase and accessories'), value: withBuy, onChanged: (v) => setState(() => withBuy = v)),
      summary(shown, all ? null : start(0)),
      section('Where the money went'),
      card(
          byType.isEmpty
              ? const Text('No expenses in this period')
              : Column(children: [
                  SizedBox(height: 180, width: 180, child: CustomPaint(painter: Donut([for (final m in byType.entries) MapEntry(colorOf(m.key), m.value)]))),
                  for (final m in byType.entries) ListTile(dense: true, leading: CircleAvatar(radius: 8, backgroundColor: colorOf(m.key)), title: Text(m.key), trailing: Text(rs(m.value))),
                ])),
      section('Spending trend'),
      card(
          SizedBox(
              height: 180,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final b in bars.entries)
                  Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    SizedBox(height: 16, child: FittedBox(child: Text(b.value > 0 ? '${b.value.round()}' : ''))),
                    Container(height: (130 * b.value / top).clamp(0, 130).toDouble(), margin: const EdgeInsets.symmetric(horizontal: 3), decoration: BoxDecoration(color: Colors.primaries[bars.keys.toList().indexOf(b.key) % Colors.primaries.length], borderRadius: BorderRadius.circular(4))),
                    Text(b.key.trim()),
                  ])),
              ]))),
    ]);
  }

  Widget history() {
    final list = currentItems.where((e) => filter == 'All' || e['type'] == filter).toList();
    var month = '';
    return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Row(children: [
          const Expanded(child: Text('Only this screen can add or edit entries.', style: TextStyle(fontSize: 11))),
          TextButton.icon(onPressed: editDrive, icon: const Icon(Icons.speed_outlined, size: 17), label: const Text('Odometer')),
        ]),
      ),
      SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            for (final t in ['All', ...cats])
              Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(t), selected: filter == t, onSelected: (_) => setState(() => filter = t)))
          ])),
      for (final e in list) ...[
        if (month != (month = e['date']!.substring(0, 7)))
          ListTile(
              title: Text(month, style: const TextStyle(fontWeight: FontWeight.bold)),
              trailing: Text(rs(sum(list.where((x) => x['date']!.startsWith(e['date']!.substring(0, 7))))))),
        ListTile(
            leading: CircleAvatar(backgroundColor: colorOf(e['type']!), child: Icon(iconOf(e['type']!), color: Colors.white)),
            title: Text('${e['type']}  ${e['note'] ?? ''}'),
            subtitle: Text('${e['date']}  ·  ₹${e['amount']}'),
            trailing: const Icon(Icons.edit),
            onTap: () => edit(e)),
      ],
    ]);
  }

  Widget analytics() {
    final now = DateTime.now();
    final allTime = analyticsPeriod == 'All time';
    final from = analyticsStart(0);
    final to = analyticsPeriod == 'Yearly' ? DateTime(from.year + 1) : analyticsStart(1);
    final expenses = currentItems.where((e) => e['type'] != 'Odometer' && (allTime || !DateTime.parse(e['date']!).isBefore(from) && DateTime.parse(e['date']!).isBefore(to))).toList();
    final count = expenses.length;
    final total = sum(expenses);
    final byType = <String, double>{
      for (final type in cats) type: sum(expenses.where((e) => e['type'] == type)),
    }..removeWhere((_, amount) => amount <= 0);
    final monthData = List.generate(3, (i) {
      final date = DateTime(now.year, now.month - 2 + i);
      final key = '${date.year}-${date.month.toString().padLeft(2, '0')}';
      return sum(currentItems.where((e) => e['date']!.startsWith(key) && e['type'] != 'Odometer'));
    });
    final forecast = monthData.fold<double>(0, (a, b) => a + b) / 3;
    final List<MapEntry<String, double>> bars = [];
    if (allTime) {
      final years = currentItems.map((e) => int.parse(e['date']!.substring(0, 4))).toList();
      final firstYear = years.isEmpty ? now.year : years.reduce((a, b) => a < b ? a : b);
      final newestYear = years.isEmpty ? now.year : (years.reduce((a, b) => a > b ? a : b) > now.year ? years.reduce((a, b) => a > b ? a : b) : now.year);
      final chartStartYear = (newestYear - 7).clamp(firstYear, newestYear);
      for (var year = chartStartYear; year <= newestYear; year++) {
        bars.add(MapEntry('$year', sum(currentItems.where((e) => e['date']!.startsWith('$year') && e['type'] != 'Odometer'))));
      }
    } else if (analyticsPeriod == 'Yearly') {
      for (var month = 1; month <= 12; month++) {
        final a = DateTime(from.year, month);
        final b = DateTime(from.year, month + 1);
        bars.add(MapEntry(
          ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][month - 1],
          sum(between(expenses, a, b)),
        ));
      }
    } else {
      final countBars = analyticsPeriod == 'Daily' ? 1 : analyticsPeriod == 'Weekly' ? 7 : ((to.difference(from).inDays + 6) ~/ 7);
      for (var i = 0; i < countBars; i++) {
        final a = analyticsPeriod == 'Daily' ? from : analyticsPeriod == 'Weekly' ? from.add(Duration(days: i)) : from.add(Duration(days: i * 7));
        var b = analyticsPeriod == 'Daily' ? to : analyticsPeriod == 'Weekly' ? a.add(const Duration(days: 1)) : a.add(const Duration(days: 7));
        if (b.isAfter(to)) b = to;
        final label = analyticsPeriod == 'Daily' ? 'Day' : analyticsPeriod == 'Weekly' ? ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][i] : 'W${i + 1}';
        bars.add(MapEntry(label, sum(between(expenses, a, b))));
      }
    }
    final maxAmount = bars.fold<double>(1, (max, item) => item.value > max ? item.value : max);
    Widget stat(String title, String value, IconData icon) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: panelColor, borderRadius: BorderRadius.circular(15), border: Border.all(color: panelBorder)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 18, color: accentColor),
              const SizedBox(height: 8),
              FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
              Text(title, style: TextStyle(fontSize: 10, color: mutedText)),
            ]),
          ),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
      const Text('Analytics', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
      Text('Spending patterns for ${currentVehicle['name']}', style: TextStyle(fontSize: 11, color: mutedText)),
      const SizedBox(height: 14),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'Daily', label: Text('Day')),
          ButtonSegment(value: 'Weekly', label: Text('Week')),
          ButtonSegment(value: 'Monthly', label: Text('Month')),
          ButtonSegment(value: 'Yearly', label: Text('Year')),
          ButtonSegment(value: 'All time', label: Text('All')),
        ],
        selected: {analyticsPeriod},
        onSelectionChanged: (value) => setState(() {
          analyticsPeriod = value.first;
          analyticsAnchor = DateTime.now();
        }),
        style: ButtonStyle(visualDensity: VisualDensity.compact, textStyle: MaterialStateProperty.all(const TextStyle(fontSize: 10))),
      ),
      if (!allTime)
        Row(children: [
          IconButton(onPressed: () => setState(() => analyticsAnchor = analyticsStart(-1)), icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: Center(
              child: Text(
                analyticsPeriod == 'Daily'
                    ? '${from.day}/${from.month}/${from.year}'
                    : analyticsPeriod == 'Weekly'
                        ? 'Week of ${from.day}/${from.month}/${from.year}'
                        : analyticsPeriod == 'Yearly'
                            ? '${from.year}'
                            : '${['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][from.month - 1]} ${from.year}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          IconButton(onPressed: to.isAfter(now) ? null : () => setState(() => analyticsAnchor = analyticsStart(1)), icon: const Icon(Icons.chevron_right)),
        ]),
      Row(children: [
        stat(allTime ? 'All-time expenses' : 'Period expenses', rs(total), Icons.currency_rupee),
        const SizedBox(width: 8),
        stat('Records', '$count', Icons.receipt_long_outlined),
        const SizedBox(width: 8),
        stat('Per record', count == 0 ? '—' : rs(total / count), Icons.insights_outlined),
      ]),
      section(allTime ? 'Yearly spending' : 'Spending trend'),
      card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(allTime ? 'Up to the last 8 years' : 'By ${analyticsPeriod.toLowerCase()}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 18),
        SizedBox(
          height: 170,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final bar in bars)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          height: (112 * bar.value / maxAmount).clamp(3, 112).toDouble(),
                          decoration: BoxDecoration(color: accentColor, borderRadius: BorderRadius.circular(5)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(bar.key, style: TextStyle(fontSize: 9, color: mutedText), overflow: TextOverflow.ellipsis),
                  ]),
                ),
              ),
          ]),
        ),
      ])),
      section('Next-month estimate'),
      card(Row(children: [
        CircleAvatar(backgroundColor: accentColor.withOpacity(.16), child: Icon(Icons.trending_up_rounded, color: accentColor)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(rs(forecast), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          Text('Estimate from dated expenses in the last 3 calendar months', style: TextStyle(fontSize: 10, color: mutedText)),
        ])),
      ])),
      section('Spending by category'),
      card(byType.isEmpty
          ? Text('No expenses to analyse yet.', style: TextStyle(color: mutedText))
          : Column(children: [
              SizedBox(height: 170, width: 170, child: CustomPaint(painter: Donut([for (final item in byType.entries) MapEntry(colorOf(item.key), item.value)]))),
              for (final item in byType.entries)
                ListTile(
                  dense: true,
                  leading: CircleAvatar(radius: 7, backgroundColor: colorOf(item.key)),
                  title: Text(item.key),
                  trailing: Text(rs(item.value)),
                ),
            ])),
    ]);
  }

  Widget fuelScreen() {
    final fuel = currentItems.where((e) => e['type'] == 'Fuel').toList();
    final litres = fuel.fold<double>(0, (a, e) => a + fuelLitres(e));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 100), children: [
      Text('Fuel log', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      const Text('Track fill-ups, price and efficiency', style: TextStyle(fontSize: 11, color: Color(0xFFA8B5AD))),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.local_gas_station_outlined, color: Color(0xFF78D9A5)), const SizedBox(height: 10), Text('${fuel.length}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)), const Text('Fill-ups', style: TextStyle(fontSize: 10, color: Color(0xFFA8B5AD)))]))),
        const SizedBox(width: 8),
        Expanded(child: card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.opacity_outlined, color: Color(0xFF78D9A5)), const SizedBox(height: 10), Text('${litres.toStringAsFixed(1)} L', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)), const Text('Fuel used', style: TextStyle(fontSize: 10, color: Color(0xFFA8B5AD)))]))),
      ]),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: ready ? () => edit(null, 'Fuel') : null,
        icon: const Icon(Icons.add),
        label: const Text('Add a fill-up'),
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF55C88A), foregroundColor: const Color(0xFF082015), minimumSize: const Size.fromHeight(48)),
      ),
      const SizedBox(height: 14),
      for (final e in fuel)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(color: const Color(0xFF17231E), borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFF26372F))),
          child: ListTile(
            onTap: () => edit(e),
            leading: const CircleAvatar(backgroundColor: Color(0xFF25382E), child: Icon(Icons.local_gas_station_outlined, color: Color(0xFF7CD9A5), size: 19)),
            title: Text((e['note'] ?? '').isEmpty ? 'Fuel fill-up' : e['note']!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            subtitle: Text('${e['date']}  ·  ${fuelLitres(e).toStringAsFixed(1)} L  ·  ${e['odo'] ?? '—'} km  ·  ${num_(e, 'price') > 0 ? '₹${e['price']}/L' : 'Price not set'}', style: const TextStyle(fontSize: 10)),
            trailing: Text('₹${e['amount']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ),
      if (fuel.isEmpty) card(const Text('Your fill-ups will appear here after you add one.')),
    ]);
  }

  Widget reminders() {
    final upcoming = currentItems.where((e) => (e['due'] ?? '').isNotEmpty).toList()
      ..sort((a, b) => a['due']!.compareTo(b['due']!));
    final today = DateTime.now();
    final midnight = DateTime(today.year, today.month, today.day);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 100), children: [
      const Text('Reminders', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      const Text('Service, insurance and renewals for this vehicle', style: TextStyle(fontSize: 11, color: Color(0xFFA8B5AD))),
      const SizedBox(height: 16),
      if (upcoming.isEmpty) card(const Text('No reminders yet. Add a service or insurance entry and set its next due date.')),
      for (final e in upcoming)
        Builder(builder: (context) {
          final due = DateTime.parse(e['due']!);
          final days = DateTime(due.year, due.month, due.day).difference(midnight).inDays;
          final overdue = days < 0;
          final label = overdue ? 'Overdue by ${-days} days' : days == 0 ? 'Due today' : 'Due in $days days';
          return Container(
            margin: const EdgeInsets.only(bottom: 9),
            decoration: BoxDecoration(color: const Color(0xFF17231E), borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFF26372F))),
            child: ListTile(
              onTap: () => edit(e),
              leading: CircleAvatar(
                backgroundColor: overdue ? const Color(0xFF482B29) : const Color(0xFF25382E),
                child: Icon(overdue ? Icons.warning_amber_rounded : iconOf(e['type']!), color: overdue ? const Color(0xFFFF9E8E) : const Color(0xFF7CD9A5), size: 19),
              ),
              title: Text((e['note'] ?? '').isEmpty ? e['type']! : e['note']!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              subtitle: Text('${e['type']}  ·  ${e['due']}', style: const TextStyle(fontSize: 10)),
              trailing: Text(label, style: TextStyle(fontSize: 9, color: overdue ? const Color(0xFFFF9E8E) : const Color(0xFF9BE3BA))),
            ),
          );
        }),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(['Home', categoryTab, 'Expenses', 'Analytics', 'Settings'][tab]),
          actions: [Padding(padding: const EdgeInsets.only(right: 12), child: vehiclePicker())],
        ),
        body: switch (tab) {
          0 => home(),
          1 => categoryPage(),
          2 => history(),
          3 => analytics(),
          _ => settings(),
        },
        floatingActionButton: ready && tab == 2 ? FloatingActionButton.extended(onPressed: edit, icon: const Icon(Icons.add), label: const Text('Log expense')) : null,
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: panelColor,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: panelBorder),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(isDark ? .24 : .10),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: NavigationBar(
                height: 72,
                backgroundColor: Colors.transparent,
                elevation: 0,
                selectedIndex: tab,
                onDestinationSelected: (i) => setState(() {
                  tab = i;
                  if (i == 2) filter = 'All';
                }),
                destinations: const [
                  NavigationDestination(icon: Icon(Icons.space_dashboard_outlined), selectedIcon: Icon(Icons.space_dashboard_rounded), label: 'Home'),
                  NavigationDestination(icon: Icon(Icons.category_outlined), selectedIcon: Icon(Icons.category_rounded), label: 'Categories'),
                  NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long_rounded), label: 'Expenses'),
                  NavigationDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights_rounded), label: 'Analytics'),
                  NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings_rounded), label: 'Settings'),
                ],
              ),
            ),
          ),
        ),
      );
}

class Form_ extends StatefulWidget {
  final Entry? old;
  final List<String> cats;
  const Form_(this.old, this.cats, {super.key});
  @override
  State<Form_> createState() => _FormState_();
}

class _FormState_ extends State<Form_> {
  late final Entry e = {'type': 'Fuel', 'date': day(DateTime.now()), ...?widget.old};

  Widget field(String k, String label, {bool number = true, int maxLines = 1}) => TextFormField(
        key: ValueKey(k),
        initialValue: e[k],
        decoration: InputDecoration(labelText: label),
        maxLines: maxLines,
        keyboardType: number ? const TextInputType.numberWithOptions(decimal: true, signed: true) : TextInputType.text,
        onChanged: (v) => e[k] = v.trim(),
      );

  Future<void> newCategory() async {
    var name = '';
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('New category'),
              content: TextField(autofocus: true, onChanged: (v) => name = v.trim()),
              actions: [TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Add'))],
            ));
    if (ok == true && name.isNotEmpty && name != 'All') setState(() => e['type'] = name);
  }

  Widget date(String k, String label) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        trailing: Text(e[k]?.isNotEmpty == true ? e[k]! : 'Select'),
        onTap: () async {
          final d = await showDatePicker(context: context, initialDate: DateTime.tryParse(e[k] ?? '') ?? DateTime.now(), firstDate: DateTime(2015), lastDate: DateTime(2045));
          if (d != null) setState(() => e[k] = day(d));
        },
      );

  @override
  Widget build(BuildContext context) {
    final t = e['type']!;
    return Scaffold(
      appBar: AppBar(title: Text(widget.old?['date'] == null ? (t == 'Fuel' ? 'Add a fill-up' : 'Log expense') : (t == 'Fuel' ? 'Edit fill-up' : 'Edit expense')), actions: [
        if (widget.old?['date'] != null) IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete), onPressed: () => Navigator.pop(context, <String, String>{})),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 8, children: [
          for (final x in {...widget.cats, t}) ChoiceChip(label: Text(x), selectedColor: colorOf(x).withOpacity(0.35), selected: t == x, onSelected: (_) => setState(() => e['type'] = x)),
          ActionChip(avatar: const Icon(Icons.add), label: const Text('New category'), onPressed: newCategory),
        ]),
        field('amount', t == 'Fuel' ? 'Total price (₹)' : 'Amount (₹)'),
        date('date', 'Date'),
        field('note', 'Note', number: false),
        if (t == 'Fuel' || t == 'Service' || t == 'Odometer') field('odo', 'Odometer (km)'),
        if (t == 'Service') field('parts', 'Parts serviced (comma separated)', number: false, maxLines: 3),
        if (t == 'Fuel') ...[
          field('litres', 'Fuel added (L)'),
          field('price', 'Price per litre (₹/L)'),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: e['fullTank'] == 'true',
            title: const Text('Full tank'),
            onChanged: (v) => setState(() => e['fullTank'] = '${v ?? false}'),
          ),
        ],
        if (t == 'Toll') field('tolls', 'Number of tolls'),
        if (['Service', 'Insurance', 'IRA Connect'].contains(t)) date('due', 'Next due date'),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            if (double.tryParse(e['amount'] ?? '') == null) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a valid amount')));
              return;
            }
            // Drop fields that belong to another type
            if (t != 'Fuel') e.remove('price');
            if (t != 'Fuel') {
              e.remove('litres');
              e.remove('fullTank');
            } else if (num_(e, 'litres') > 0 && num_(e, 'price') <= 0) {
              e['price'] = (num_(e, 'amount') / num_(e, 'litres')).toStringAsFixed(2);
            }
            if (t != 'Toll') e.remove('tolls');
            if (t != 'Service') e.remove('parts');
            if (t != 'Fuel' && t != 'Service' && t != 'Odometer') e.remove('odo');
            if (!['Service', 'Insurance', 'IRA Connect'].contains(t)) e.remove('due');
            Navigator.pop(context, e);
          },
          child: const Text('Save'),
        ),
      ]),
    );
  }
}

IconData iconOf(String t) =>
    const {
      'Fuel': Icons.local_gas_station_rounded,
      'Toll': Icons.toll_rounded,
      'Service': Icons.build_rounded,
      'Wash': Icons.local_car_wash_rounded,
      'Insurance': Icons.shield_rounded,
      'IRA Connect': Icons.wifi_tethering_rounded,
      'Accessory': Icons.shopping_bag_rounded,
      'Purchase': Icons.directions_car_rounded,
    }[t] ??
    Icons.label_rounded;

IconData vehicleIcon(String type) => switch (type) {
      'Car' => Icons.directions_car_rounded,
      'Bike' => Icons.two_wheeler_rounded,
      'Scooter' => Icons.electric_scooter_rounded,
      'Bicycle' => Icons.pedal_bike_rounded,
      _ => Icons.directions_rounded,
    };

Color colorOf(String t) {
  const palette = [
    Color(0xFF72D7A0),
    Color(0xFF59B8D3),
    Color(0xFFF2A36B),
    Color(0xFFD58BD8),
    Color(0xFF7E9DE8),
    Color(0xFFE5C867),
  ];
  final i = types.indexOf(t);
  return palette[(i >= 0 ? i : t.codeUnits.fold(0, (a, b) => a + b)) % palette.length];
}

class Donut extends CustomPainter {
  final List<MapEntry<Color, double>> parts;
  Donut(this.parts);
  @override
  void paint(Canvas canvas, Size size) {
    final total = parts.fold<double>(0, (a, p) => a + p.value);
    var angle = -1.5708;
    for (final p in parts) {
      final sweep = p.value / total * 6.2832;
      canvas.drawArc((Offset.zero & size).deflate(18), angle, sweep, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 34
        ..color = p.key);
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(Donut old) => true;
}
