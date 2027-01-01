// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

// Lecture des guides XMLTV. Ils dépassent parfois 100 Mo : le fichier est lu
// par morceaux et seules les chaînes de la source sont gardées.
import 'dart:convert';
import 'dart:io';

import 'models.dart';

/// Forme comparable d'un identifiant de chaîne.
String guideId(String id) => id.trim().toLowerCase();

final _prefix = RegExp(r'^\s*(?:\|[^|]{2,4}\||\[[a-z]{2,3}\]|[a-z]{2,3}\s*[:|])');
final _quality = RegExp(
  r'(?<![\p{L}\p{N}])(?:uhd|fhd|hd|sd|4k|hevc|h\.?26[45]|1080p?|720p?|raw)'
  r'(?![\p{L}\p{N}])',
  unicode: true,
);
final _punctuation = RegExp(r'[^\p{L}\p{N}+]', unicode: true);

/// Forme comparable d'un nom : « FR: TF1 FHD » et « TF1 » se retrouvent.
String guideName(String name) {
  final lower = name.toLowerCase();
  final short = lower
      .replaceFirst(_prefix, '')
      .replaceAll(_quality, '')
      .replaceAll(_punctuation, '');
  return short.isEmpty ? lower.trim() : short;
}

class GuideData {
  GuideData({
    required this.programmes,
    required this.names,
    required this.loaded,
  });

  /// Programmes de chaque identifiant XMLTV.
  final Map<String, List<Programme>> programmes;

  /// Identifiant XMLTV de chaque nom de chaîne reconnu.
  final Map<String, String> names;

  /// Date du téléchargement.
  final int loaded;

  List<Programme> of(Channel channel) {
    final byId = programmes[guideId(channel.tvgId)];
    if (byId != null) return byId;
    for (final name in [channel.tvgName, channel.title]) {
      if (name.isEmpty) continue;
      final byName = programmes[names[guideName(name)]];
      if (byName != null) return byName;
    }
    return const [];
  }

  Map<String, dynamic> toJson() => {
        'loaded': loaded,
        'names': names,
        'programmes': {
          for (final e in programmes.entries)
            e.key: [
              for (final p in e.value)
                [p.start, p.stop, p.title, p.description],
            ],
        },
      };

  factory GuideData.fromJson(Map<String, dynamic> j) => GuideData(
        loaded: j['loaded'] as int,
        names: (j['names'] as Map).cast<String, String>(),
        programmes: {
          for (final e in (j['programmes'] as Map<String, dynamic>).entries)
            e.key: [
              for (final p in e.value as List)
                Programme(
                  start: p[0] as int,
                  stop: p[1] as int,
                  title: p[2] as String,
                  description: p[3] as String,
                ),
            ],
        },
      );
}

GuideData readGuide(String path) => GuideData.fromJson(
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>);

typedef GuideRequest = ({
  List<String> files,
  Set<String> ids,
  Set<String> names,
  int now,
  String cache,
});

/// Lit les fichiers, compressés ou non, et enregistre le résultat.
Future<GuideData> parseGuide(GuideRequest request) async {
  final reader = XmltvReader(
    ids: request.ids,
    names: request.names,
    from: request.now - 2 * 3600,
    to: request.now + 36 * 3600,
  );
  for (final path in request.files) {
    try {
      await _read(File(path), reader);
    } catch (_) {
      // Fichier tronqué : le début reste utilisable.
    }
  }
  final data = reader.finish(request.now);
  if (data.programmes.isNotEmpty) {
    final temporary = File('${request.cache}.tmp');
    temporary.writeAsStringSync(jsonEncode(data.toJson()), flush: true);
    temporary.renameSync(request.cache);
  }
  return data;
}

Future<void> _read(File file, XmltvReader reader) async {
  final magic = await file.openRead(0, 2).expand((b) => b).toList();
  Stream<List<int>> bytes = file.openRead();
  if (magic.length == 2 && magic[0] == 0x1f && magic[1] == 0x8b) {
    bytes = bytes.transform(gzip.decoder);
  }
  Sink<List<int>>? decoder;
  try {
    await for (final chunk in bytes) {
      if (decoder == null) {
        final head = latin1.decode(chunk.take(200).toList()).toLowerCase();
        decoder = head.contains('iso-8859') || head.contains('windows-125')
            ? latin1.decoder.startChunkedConversion(reader)
            : const Utf8Decoder(allowMalformed: true)
                .startChunkedConversion(reader);
      }
      decoder.add(chunk);
    }
  } finally {
    decoder?.close();
  }
}

RegExp _attribute(String name) => RegExp('\\s$name\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\')');

final _id = _attribute('id');
final _channel = _attribute('channel');
final _start = _attribute('start');
final _stop = _attribute('stop');
final _name = RegExp(r'<display-name[^>]*>([\s\S]*?)</display-name>');
final _title = RegExp(r'<title[^>]*>([\s\S]*?)</title>');
final _description = RegExp(r'<desc[^>]*>([\s\S]*?)</desc>');
final _entity = RegExp(r'&(#x[0-9a-fA-F]+|#\d+|\w+);');
final _spaces = RegExp(r'\s+');

String _value(RegExp attribute, String tag) {
  final match = attribute.firstMatch(tag);
  return _decode(match?.group(1) ?? match?.group(2) ?? '');
}

String _decode(String text) {
  if (text.contains('<![CDATA[')) {
    return text.replaceAll('<![CDATA[', '').replaceAll(']]>', '');
  }
  if (!text.contains('&')) return text;
  return text.replaceAllMapped(_entity, (match) {
    final name = match[1]!;
    if (name.startsWith('#')) {
      final code = name.startsWith('#x')
          ? int.tryParse(name.substring(2), radix: 16)
          : int.tryParse(name.substring(1));
      return code == null || code > 0x10ffff
          ? match[0]!
          : String.fromCharCode(code);
    }
    return const {
          'amp': '&',
          'lt': '<',
          'gt': '>',
          'quot': '"',
          'apos': "'",
          'nbsp': ' ',
        }[name] ??
        match[0]!;
  });
}

String _text(RegExp element, String block) =>
    _decode(element.firstMatch(block)?.group(1) ?? '')
        .replaceAll(_spaces, ' ')
        .trim();

final _date =
    RegExp(r'^(\d{4})(\d\d)(\d\d)(\d\d)(\d\d)(\d\d)?\s*(?:([+-])(\d\d):?(\d\d))?');

/// « 20270101205000 +0100 », en secondes depuis 1970. 0 si c'est illisible.
int parseXmltvDate(String text) {
  final m = _date.firstMatch(text.trim());
  if (m == null) return 0;
  int part(int i) => int.parse(m[i] ?? '0');
  final utc = DateTime.utc(part(1), part(2), part(3), part(4), part(5), part(6))
          .millisecondsSinceEpoch ~/
      1000;
  final offset = (part(8) * 60 + part(9)) * 60;
  return m[7] == '-' ? utc + offset : utc - offset;
}

/// Reçoit le texte par morceaux et en retient les programmes utiles.
class XmltvReader implements Sink<String> {
  XmltvReader({
    required this.ids,
    required this.names,
    required this.from,
    required this.to,
  });

  final Set<String> ids;
  final Set<String> names;

  /// Période gardée.
  final int from, to;

  final _programmes = <String, List<Programme>>{};
  final _names = <String, String>{};
  final _named = <String>{};
  var _buffer = '';

  @override
  void add(String chunk) {
    final text = _buffer + chunk;
    var position = 0;
    var channel = text.indexOf('<channel');
    var programme = text.indexOf('<programme');
    while (true) {
      if (channel >= 0 && channel < position) {
        channel = text.indexOf('<channel', position);
      }
      if (programme >= 0 && programme < position) {
        programme = text.indexOf('<programme', position);
      }
      if (channel < 0 && programme < 0) {
        // Une balise peut être coupée entre deux morceaux.
        final tail = text.length - 12;
        _buffer = text.substring(tail > position ? tail : position);
        return;
      }
      final isChannel = programme < 0 || channel >= 0 && channel < programme;
      final start = isChannel ? channel : programme;
      final closing = isChannel ? '</channel>' : '</programme>';
      final tagEnd = text.indexOf('>', start);
      if (tagEnd > 0 && text[tagEnd - 1] == '/') {
        position = tagEnd + 1;
        continue;
      }
      final end = tagEnd < 0 ? -1 : text.indexOf(closing, tagEnd);
      if (end < 0) {
        // Un élément jamais refermé ne doit pas remplir la mémoire.
        _buffer =
            text.length - start > 4 << 20 ? '' : text.substring(start);
        return;
      }
      final tag = text.substring(start, tagEnd);
      final content = text.substring(tagEnd + 1, end);
      isChannel ? _addChannel(tag, content) : _addProgramme(tag, content);
      position = end + closing.length;
    }
  }

  @override
  void close() => _buffer = '';

  void _addChannel(String tag, String content) {
    final id = guideId(_value(_id, tag));
    if (id.isEmpty) return;
    for (final match in _name.allMatches(content)) {
      final name = guideName(_decode(match[1]!));
      if (!names.contains(name)) continue;
      _names.putIfAbsent(name, () => id);
      _named.add(id);
    }
  }

  void _addProgramme(String tag, String content) {
    final id = guideId(_value(_channel, tag));
    if (!ids.contains(id) && !_named.contains(id)) return;
    final start = parseXmltvDate(_value(_start, tag));
    final stop = parseXmltvDate(_value(_stop, tag));
    if (start == 0 || start >= to) return;
    if ((stop > start ? stop : start + 3 * 3600) <= from) return;
    final title = _text(_title, content);
    if (title.isEmpty) return;
    final description = _text(_description, content);
    _programmes.putIfAbsent(id, () => []).add(Programme(
          start: start,
          stop: stop,
          title: title,
          description: description.length > 400
              ? '${description.substring(0, 400).trimRight()}…'
              : description,
        ));
  }

  /// Trie, retire les doublons et complète les heures de fin manquantes.
  GuideData finish(int now) => GuideData(
        loaded: now,
        names: _names,
        programmes: _programmes.map((id, list) => MapEntry(id, tidy(list))),
      );
}

List<Programme> tidy(List<Programme> list) {
  list.sort((a, b) => a.start.compareTo(b.start));
  final result = <Programme>[];
  for (var i = 0; i < list.length; i++) {
    final p = list[i];
    if (i + 1 < list.length && list[i + 1].start == p.start) continue;
    final next = i + 1 < list.length ? list[i + 1].start : p.start + 3600;
    result.add(Programme(
      start: p.start,
      stop: p.stop > p.start && p.stop < next ? p.stop : next,
      title: p.title,
      description: p.description,
    ));
  }
  return result;
}
