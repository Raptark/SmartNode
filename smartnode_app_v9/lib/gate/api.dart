import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiError implements Exception {
  final String msg;
  final int code;
  ApiError(this.msg, [this.code = 0]);
  @override
  String toString() => msg;
}

/// كل الكلام مع البوردة (نفس الـAPI اللي الصفحة بتستخدمه).
class Api {
  static final Api I = Api._();
  Api._();

  String base = 'http://192.168.4.1';
  String token = '';
  String user = '';
  bool admin = false;

  /// البوابة المفتوحة دلوقتي (أبلكيشن بيتي ممكن يبقى فيه أكتر من بوابة)
  Gate? gate;

  void use(Gate g) {
    gate = g;
    base = g.base;
    token = g.token;
    user = g.user;
    admin = g.admin;
  }

  Future<void> save() async {
    final g = gate;
    if (g == null) return;
    g
      ..base = base
      ..token = token
      ..user = user
      ..admin = admin;
    await Gates.save();
  }

  static String normBase(String s) {
    s = s.trim();
    if (s.isEmpty) return 'http://192.168.4.1';
    if (!s.startsWith('http://') && !s.startsWith('https://')) s = 'http://$s';
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  Future<dynamic> get(String path) => _send('GET', path, null);
  Future<dynamic> post(String path, [Map<String, dynamic>? body]) => _send('POST', path, body ?? {});

  Future<dynamic> _send(String method, String path, Map<String, dynamic>? body) async {
    final uri = Uri.parse('$base$path');
    final headers = {'X-Token': token, 'Content-Type': 'application/json'};
    http.Response r;
    try {
      if (method == 'GET') {
        r = await http.get(uri, headers: headers).timeout(const Duration(seconds: 12));
      } else {
        r = await http.post(uri, headers: headers, body: jsonEncode(body)).timeout(const Duration(seconds: 15));
      }
    } catch (_) {
      throw ApiError('البوردة مش بترد. اتأكد إنك على نفس الواي فاي وإن العنوان صح.');
    }
    dynamic j;
    try {
      j = jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      j = null;
    }
    final errMsg = (j is Map && j['err'] != null) ? j['err'].toString() : null;
    if (r.statusCode == 401) throw ApiError(errMsg ?? 'سجّل دخول تاني', 401);
    if (r.statusCode != 200 || errMsg != null) throw ApiError(errMsg ?? 'حصل خطأ (${r.statusCode})', r.statusCode);
    return j;
  }

  Future<void> login(String u, String p) async {
    final j = await post('/api/login', {'u': u, 'p': p});
    token = (j['token'] ?? '').toString();
    user = (j['user'] ?? u).toString();
    admin = j['admin'] == true;
    await save();
  }

  Future<void> logout() async {
    try {
      await post('/api/logout');
    } catch (_) {}
    token = '';
    admin = false;
    await save();
  }
}


/// بوابة محفوظة في الأبلكيشن
class Gate {
  String id, name, base, token, user;
  bool admin;
  Gate({required this.id, this.name = 'بوابة الباب', this.base = 'http://192.168.4.1', this.token = '', this.user = '', this.admin = false});
  Map<String, dynamic> toJson() => {'id': id, 'n': name, 'b': base, 't': token, 'u': user, 'a': admin};
  static Gate fromJson(Map<String, dynamic> j) =>
      Gate(id: '${j['id']}', name: '${j['n'] ?? 'بوابة الباب'}', base: '${j['b'] ?? 'http://192.168.4.1'}', token: '${j['t'] ?? ''}', user: '${j['u'] ?? ''}', admin: j['a'] == true);
}

class Gates {
  static final List<Gate> list = [];

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    list.clear();
    try {
      for (final e in (jsonDecode(p.getString('gates') ?? '[]') as List)) {
        list.add(Gate.fromJson(e as Map<String, dynamic>));
      }
    } catch (_) {}
  }

  static Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('gates', jsonEncode(list.map((g) => g.toJson()).toList()));
  }

  /// بوابة بالعنوان ده، ولو مش موجودة تتضاف
  static Future<Gate> byBase(String base, {String? name, String? id}) async {
    await load();
    final b = Api.normBase(base);
    for (final g in list) {
      if (g.base == b || (id != null && g.id == id)) {
        g.base = b;
        await save();
        return g;
      }
    }
    final g = Gate(id: id ?? DateTime.now().millisecondsSinceEpoch.toString(), base: b, name: name ?? 'بوابة الباب');
    list.add(g);
    await save();
    return g;
  }
}
