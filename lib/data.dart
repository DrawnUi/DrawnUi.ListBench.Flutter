// Same seeded data and the same four timed phases as DrawnUi.ListBench (BenchmarkListViewModel.cs), which takes
// them from the "Virtual list (10k items)" benchmark of the HorusStudio Material Design Controls sample.
import 'dart:convert';
import 'dart:ui' show Color;

const itemCount = 10000;
const dataSeed = 42;

/// System.Random(seed) of .NET (the seeded, Knuth subtractive generator), so this app gets byte-identical data.
class DotNetRandom {
  static const _mbig = 2147483647;
  static const _mseed = 161803398;
  final _seed = List<int>.filled(56, 0);
  int _inext = 0, _inextp = 21;

  DotNetRandom(int seed) {
    var mj = _mseed - seed.abs();
    _seed[55] = mj;
    var mk = 1, ii = 0;
    for (var i = 1; i < 55; i++) {
      if ((ii += 21) >= 55) ii -= 55;
      _seed[ii] = mk;
      mk = mj - mk;
      if (mk < 0) mk += _mbig;
      mj = _seed[ii];
    }
    for (var k = 1; k < 5; k++) {
      for (var i = 1; i < 56; i++) {
        var n = i + 30;
        if (n >= 55) n -= 55;
        _seed[i] -= _seed[1 + n];
        if (_seed[i] < 0) _seed[i] += _mbig;
      }
    }
  }

  int _sample() {
    if (++_inext >= 56) _inext = 1;
    if (++_inextp >= 56) _inextp = 1;
    var r = _seed[_inext] - _seed[_inextp];
    if (r == _mbig) r--;
    if (r < 0) r += _mbig;
    _seed[_inext] = r;
    return r;
  }

  double nextDouble() => _sample() * (1.0 / _mbig);
  int next(int max) => (nextDouble() * max).toInt();
  int nextRange(int min, int max) => (nextDouble() * (max - min)).toInt() + min;
}

const _firstNames = [
  'James', 'Olivia', 'Ethan', 'Emma', 'Liam', 'Ava', 'Noah', 'Sophia', //
  'Mason', 'Isabella', 'Lucas', 'Mia', 'Henry', 'Charlotte', 'Owen', 'Amelia',
  'Jack', 'Harper', 'Leo', 'Evelyn', 'Nathan', 'Grace', 'Oliver', 'Chloe',
];
const _lastNames = [
  'Bennett', 'Carter', 'Mitchell', 'Harrison', 'Brooks', 'Sullivan', 'Parker', 'Hayes', //
  'Coleman', 'Foster', 'Reeves', 'Wallace', 'Hudson', 'Barrett', 'Fletcher', 'Grayson',
  'Whitaker', 'Sinclair', 'Prescott', 'Ashford', 'Donovan', 'Kingsley', 'Marshall', 'Rowland',
];
const _domains = ['acme.io', 'northwind.co', 'globex.com', 'initech.dev'];
const _departments = [
  'Engineering', 'Engineering', 'Engineering', 'Engineering', 'Sales', 'Sales', 'Sales', //
  'Marketing', 'Marketing', 'Design', 'Design', 'Finance', 'HR',
];
const _tags = [
  ['senior', 'backend'], ['remote', 'fulltime'], ['junior', 'frontend'], //
  ['lead', 'mobile'], ['contract', 'data'], ['intern', 'devops'],
];

const scoreHigh = Color(0xFF2E7D32), scoreMid = Color(0xFFEF6C00), scoreLow = Color(0xFFB3261E);
const activeColor = Color(0xFF2E7D32), inactiveColor = Color(0xFF79747E);
const _avatarPalette = [
  Color(0xFF5E35B1), Color(0xFF00897B), Color(0xFFC2185B), Color(0xFF1E88E5), //
  Color(0xFFF4511E), Color(0xFF43A047), Color(0xFF6D4C41), Color(0xFF3949AB),
];

/// Uneven rows: a bio of 1 to 4 lines, picked by index so every runtime sees the same text.
const _bioPool = [
  'Ships features.',
  'Owns the release pipeline and keeps the build green across every platform we support.',
  'Leads the mobile guild. Mentors new hires, reviews most pull requests and writes the internal style guide for the apps.',
  'Data person. Builds dashboards, cleans pipelines, answers the questions nobody else can, and still finds time to run the monthly knowledge-sharing session for the whole department.',
  'Remote since 2019.',
  'Designs the onboarding flow and tests every screen with real users before it ships.',
];

String _two(int v) => v < 10 ? '0$v' : '$v';

String buildJson(int count) {
  final rng = DotNetRandom(dataSeed);
  final sb = StringBuffer('[');
  final base = DateTime.utc(2020, 1, 1);
  for (var i = 0; i < count; i++) {
    final first = _firstNames[rng.next(_firstNames.length)];
    final last = _lastNames[rng.next(_lastNames.length)];
    final dept = _departments[rng.next(_departments.length)];
    final tags = _tags[rng.next(_tags.length)];
    final score = ((rng.nextDouble() + rng.nextDouble() + rng.nextDouble()) / 3 * 100).clamp(0, 100).toInt();
    final d = base.add(Duration(days: rng.nextRange(0, 2190)));
    final date = '${d.year}-${_two(d.month)}-${_two(d.day)}';
    final active = rng.nextDouble() > 0.22 ? 'true' : 'false';
    final domain = _domains[rng.next(_domains.length)];
    final email = '$first.$last${i % 97}@$domain'.toLowerCase();
    sb.write('{"id":$i,"name":"$first $last","email":"$email","department":"$dept","score":$score,'
        '"registered_at":"$date","tags":["${tags[0]}","${tags[1]}"],"is_active":$active}');
    if (i < count - 1) sb.write(',');
  }
  sb.write(']');
  return sb.toString();
}

class RawDto {
  final int id, score;
  final String name, email, department, registeredAt;
  final List<String> tags;
  final bool isActive;

  RawDto.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        name = j['name'] as String,
        email = j['email'] as String,
        department = j['department'] as String,
        score = j['score'] as int,
        registeredAt = j['registered_at'] as String,
        tags = (j['tags'] as List).cast<String>(),
        isActive = j['is_active'] as bool;
}

class BenchmarkItem {
  final int index, score;
  final String title, email, department, scoreText, tag1, tag2, statusLabel, initials;
  String formattedDate;
  final Color scoreColor, statusColor, avatarColor;

  BenchmarkItem._(RawDto dto, this.index)
      : score = dto.score,
        title = dto.name,
        email = dto.email,
        department = dto.department,
        scoreText = '${dto.score}',
        formattedDate = dto.registeredAt,
        tag1 = dto.tags.isNotEmpty ? dto.tags[0] : '',
        tag2 = dto.tags.length > 1 ? dto.tags[1] : '',
        scoreColor = dto.score >= 75 ? scoreHigh : dto.score >= 40 ? scoreMid : scoreLow,
        statusColor = dto.isActive ? activeColor : inactiveColor,
        statusLabel = dto.isActive ? 'Active' : 'Inactive',
        initials = _initials(dto.name).toUpperCase(),
        avatarColor = _avatarPalette[dto.id % _avatarPalette.length];

  static String _initials(String name) {
    final parts = name.split(' ');
    return parts.length >= 2 ? '${parts[0][0]}${parts[1][0]}' : name.isNotEmpty ? name[0] : '?';
  }

  String get bio => _bioPool[index % _bioPool.length];
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

typedef PhasesResult = ({int json, int linq, int dates, int total, List<BenchmarkItem> items});

/// Phases 1-3 of the benchmark (run off the UI thread, as the bench runs them in Task.Run).
PhasesResult runPhases(String json) {
  final total = Stopwatch()..start();
  final sw = Stopwatch()..start();
  final dtos = (jsonDecode(json) as List).map((e) => RawDto.fromJson(e as Map<String, dynamic>)).toList();
  final ms1 = sw.elapsedMilliseconds;

  // map + sort by score desc; ties keep the source order, as LINQ OrderByDescending (a stable sort) does
  sw.reset();
  final list = [for (var i = 0; i < dtos.length; i++) BenchmarkItem._(dtos[i], i + 1)]
    ..sort((a, b) => b.score != a.score ? b.score - a.score : a.index - b.index);
  final ms2 = sw.elapsedMilliseconds;

  sw.reset();
  for (final item in list) {
    final dt = DateTime.tryParse(item.formattedDate);
    if (dt != null) item.formattedDate = '${_months[dt.month - 1]} ${_two(dt.day)}, ${dt.year}';
  }
  final ms3 = sw.elapsedMilliseconds;

  return (json: ms1, linq: ms2, dates: ms3, total: total.elapsedMilliseconds, items: list);
}
