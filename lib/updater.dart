// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'version.dart';

/// Page à ouvrir soi-même quand la mise à jour automatique est impossible.
const releasesPage = 'github.com/soafone-sketch/ratel/releases';

const _feed = String.fromEnvironment(
  'UPDATE_FEED',
  defaultValue:
      'https://api.github.com/repos/soafone-sketch/ratel/releases/latest',
);

class UpdateException implements Exception {
  const UpdateException(this.message);
  final String message;
}

/// Vrai si [version] est plus récente que [current].
bool isNewer(String version, String current) {
  List<int> parts(String v) =>
      [for (final p in v.split('.')) int.tryParse(p) ?? 0];
  final a = parts(version), b = parts(current);
  for (var i = 0; i < a.length || i < b.length; i++) {
    final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// Version publiée sur GitHub, avec le fichier destiné à cet appareil.
class Release {
  const Release({
    required this.version,
    required this.notes,
    required this.file,
    required this.url,
    required this.sha256,
    required this.size,
  });

  final String version;
  final String notes;
  final String file;
  final Uri url;
  final String sha256;
  final int size;

  /// null s'il n'y a pas de fichier pour cet appareil.
  static Release? fromJson(Map<String, dynamic> json, String file) {
    for (final asset in json['assets'] as List) {
      if (asset['name'] != file) continue;
      final digest = asset['digest'] as String? ?? '';
      // Sans empreinte, impossible de vérifier le téléchargement.
      if (!digest.startsWith('sha256:')) return null;
      return Release(
        version: (json['tag_name'] as String).replaceFirst('v', ''),
        notes: (json['body'] as String? ?? '')
            .replaceAll('\r', '')
            .replaceAll('\n  ', ' ')
            .replaceAll(RegExp('^- ', multiLine: true), '• ')
            .trim(),
        file: file,
        url: Uri.parse(asset['browser_download_url'] as String),
        sha256: digest.substring(7).toLowerCase(),
        size: asset['size'] as int,
      );
    }
    return null;
  }
}

enum UpdateStep { idle, checking, downloading, installing }

/// Cherche, télécharge et installe les nouvelles versions.
///
/// Les réglages sont rangés ailleurs que l'application : ils sont conservés.
class Updater extends ChangeNotifier {
  Updater(
    this.folder, {
    http.Client? client,
    this.current = appVersion,
    String? file,
    Future<void> Function(File archive)? install,
    this.beforeInstall,
  })  : _client = client ?? http.Client(),
        _file = file ??
            (Platform.isAndroid
                ? 'ratel-android.apk'
                : Platform.isWindows
                    ? 'ratel-windows.zip'
                    : 'ratel-linux.tar.gz') {
    _install = install ?? _platformInstall;
  }

  /// Dossier du téléchargement.
  final Directory folder;
  final String current;

  /// Appelé juste avant l'installation, pour enregistrer les réglages.
  final Future<void> Function()? beforeInstall;

  final http.Client _client;
  final String _file;
  late final Future<void> Function(File archive) _install;

  UpdateStep step = UpdateStep.idle;

  /// Version plus récente que celle-ci, si elle existe.
  Release? release;

  /// Résultat de la dernière vérification ou dernière erreur.
  String? message;

  /// De 0 à 1 pendant le téléchargement.
  double progress = 0;

  /// Masque l'annonce jusqu'au prochain démarrage.
  bool dismissed = false;

  void dismiss() {
    dismissed = true;
    notifyListeners();
  }

  void _set(UpdateStep value, [String? text]) {
    step = value;
    message = text;
    notifyListeners();
  }

  DateTime? _lastCheck;

  /// Vérifie en silence, sauf si c'est déjà fait depuis moins de 12 heures.
  Future<void> checkSometimes() async {
    final last = _lastCheck;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(hours: 12)) {
      return;
    }
    await check(quiet: true);
  }

  /// [quiet] : au démarrage, une absence de réseau n'est pas signalée.
  Future<void> check({bool quiet = false}) async {
    if (step != UpdateStep.idle) return;
    _lastCheck = DateTime.now();
    _set(UpdateStep.checking);
    try {
      final response = await _client.get(Uri.parse(_feed), headers: {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'RATEL/$current',
      }).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw UpdateException('GitHub a répondu ${response.statusCode}.');
      }
      final found = Release.fromJson(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
        _file,
      );
      if (found != null && isNewer(found.version, current)) {
        release = found;
        if (!quiet) dismissed = false;
        _set(UpdateStep.idle);
      } else {
        release = null;
        await _clean();
        _set(UpdateStep.idle, 'RATEL est à jour.');
      }
    } catch (e) {
      _set(
        UpdateStep.idle,
        quiet
            ? null
            : e is UpdateException
                ? e.message
                : 'Vérification impossible. Réessayez plus tard.',
      );
    }
  }

  Future<void> _clean() async {
    try {
      if (await folder.exists()) await folder.delete(recursive: true);
    } catch (_) {
      // Un ancien téléchargement peut rester sans gêner.
    }
  }

  /// Télécharge puis installe [release]. Sur ordinateur, l'appli redémarre.
  Future<void> update() async {
    final target = release;
    if (target == null || step != UpdateStep.idle) return;
    dismissed = false;
    progress = 0;
    _set(UpdateStep.downloading);
    try {
      final archive = await _download(target);
      _set(UpdateStep.installing);
      await beforeInstall?.call();
      await _install(archive);
    } on UpdateException catch (e) {
      _set(UpdateStep.idle, e.message);
    } on FileSystemException {
      _set(
        UpdateStep.idle,
        'RATEL ne peut pas écrire dans son dossier ou le disque est plein. '
        'Vous pouvez télécharger la version sur $releasesPage',
      );
    } catch (_) {
      _set(UpdateStep.idle, 'Mise à jour impossible. Réessayez plus tard.');
    }
  }

  Future<File> _download(Release target) async {
    final file = File('${folder.path}/${target.version}-${target.file}');
    if (await file.exists() && await _matches(file, target)) return file;
    await _clean();
    await folder.create(recursive: true);
    final response = await _client
        .send(http.Request('GET', target.url))
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw UpdateException(
          'Le téléchargement a échoué (${response.statusCode}).');
    }
    final output = file.openWrite();
    var received = 0;
    try {
      await output.addStream(
        response.stream.timeout(const Duration(seconds: 30)).map((chunk) {
          received += chunk.length;
          final value = (received / target.size).clamp(0.0, 1.0);
          if (value - progress >= 0.01 || value == 1) {
            progress = value;
            notifyListeners();
          }
          return chunk;
        }),
      );
    } finally {
      await output.close();
    }
    if (!await _matches(file, target)) {
      await _clean();
      throw const UpdateException(
          'Le fichier reçu est abîmé : rien n’a été installé. Réessayez.');
    }
    return file;
  }

  Future<bool> _matches(File file, Release target) async =>
      (await sha256.bind(file.openRead()).first).toString() == target.sha256;

  // --- Installation propre à chaque système ---------------------------------

  Future<void> _platformInstall(File archive) {
    if (Platform.isAndroid) return _installAndroid(archive);
    // À lire avant de déplacer les fichiers.
    final executable = File(Platform.resolvedExecutable);
    return Platform.isWindows
        ? _installWindows(archive, executable)
        : _installLinux(archive, executable);
  }

  static const _channel = MethodChannel('ratel/update');

  /// Android affiche sa propre confirmation, puis ferme l'application.
  Future<void> _installAndroid(File archive) async {
    try {
      await _channel.invokeMethod<void>('install', {'path': archive.path});
    } on PlatformException catch (e) {
      throw UpdateException(e.code == 'aborted'
          ? 'Installation annulée.'
          : 'Android a refusé la mise à jour. ${e.message ?? ''}'.trim());
    }
  }

  Future<void> _installLinux(File archive, File executable) async {
    final target = executable.parent;
    final staged = await unpack(archive, target);
    await replaceBundle(staged, target);
    await staged.parent.delete(recursive: true);
    await _refreshLinuxIcon(target);
    await _clean();
    await Process.start(executable.path, const [],
        mode: ProcessStartMode.detached);
    exit(0);
  }

  /// Le menu des applications garde une copie du logo.
  Future<void> _refreshLinuxIcon(Directory target) async {
    try {
      final data = Platform.environment['XDG_DATA_HOME'] ??
          '${Platform.environment['HOME']}/.local/share';
      final icon =
          '$data/icons/hicolor/512x512/apps/fr.soafone.ratel.png';
      if (!await File(icon).exists()) return;
      await File('${target.path}/data/flutter_assets/branding/logo.png')
          .copy(icon);
    } catch (_) {
      // L'ancien logo reste alors dans le menu.
    }
  }

  /// Windows verrouille les fichiers d'une application ouverte : un script
  /// attend sa fermeture, remplace les fichiers et la relance.
  Future<void> _installWindows(File archive, File executable) async {
    final target = executable.parent;
    final staged = await unpack(archive, target);
    await startWindowsScript(
      staged: staged,
      executable: executable,
      waitFor: pid,
      folder: folder,
    );
    exit(0);
  }
}

/// Décompresse [archive] à côté de l'application, donc sur le même disque.
/// Renvoie le dossier qui contient l'application.
Future<Directory> unpack(File archive, Directory target) async {
  final work = Directory('${target.path}/.update');
  if (await work.exists()) await work.delete(recursive: true);
  final output = await Directory('${work.path}/new').create(recursive: true);
  // Le tar de Windows 10 sait aussi lire les fichiers zip.
  final tar = Platform.isWindows
      ? '${Platform.environment['SystemRoot'] ?? r'C:\Windows'}'
          r'\System32\tar.exe'
      : 'tar';
  final result =
      await Process.run(tar, ['-xf', archive.path, '-C', output.path]);
  final folders = [
    if (result.exitCode == 0)
      await for (final entry in output.list())
        if (entry is Directory) entry,
  ];
  if (folders.length != 1) {
    await work.delete(recursive: true);
    throw const UpdateException('L’archive reçue est illisible.');
  }
  // Remonte d'un niveau : le dossier parent sera supprimé à la fin.
  return folders.single.rename('${work.path}/bundle');
}

String _name(FileSystemEntity entry) =>
    entry.path.split(RegExp(r'[/\\]')).last;

/// Remplace les fichiers de [target] par ceux de [staged]. En cas d'échec,
/// les anciens sont remis en place. Les autres fichiers ne sont pas touchés.
Future<void> replaceBundle(Directory staged, Directory target) async {
  final backup =
      await Directory('${staged.parent.path}/old').create(recursive: true);
  final done = <String>[];
  Future<void> move(String from, String to) async {
    await switch (await FileSystemEntity.type(from, followLinks: false)) {
      FileSystemEntityType.notFound => Future<void>.value(),
      FileSystemEntityType.directory => Directory(from).rename(to),
      FileSystemEntityType.link => Link(from).rename(to),
      _ => File(from).rename(to),
    };
  }

  try {
    for (final entry in await staged.list().toList()) {
      final name = _name(entry);
      done.add(name);
      await move('${target.path}/$name', '${backup.path}/$name');
      await move(entry.path, '${target.path}/$name');
    }
  } catch (_) {
    for (final name in done.reversed) {
      final old = '${backup.path}/$name', place = '${target.path}/$name';
      if (await FileSystemEntity.type(old, followLinks: false) ==
          FileSystemEntityType.notFound) {
        continue;
      }
      await move(place, '${staged.path}/$name');
      await move(old, place);
    }
    rethrow;
  }
}

/// Même travail que [replaceBundle], une fois l'application fermée.
/// Uniquement en ASCII : PowerShell 5 lirait mal les accents.
const _windowsScript = r'''
param([int]$Wait, [string]$Staged, [string]$Exe, [string]$Download)
$ErrorActionPreference = 'Stop'
$target = Split-Path -LiteralPath $Exe
$work = Split-Path -LiteralPath $Staged
$backup = Join-Path $work 'old'
Wait-Process -Id $Wait -Timeout 60 -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $backup | Out-Null

function Move-Retry($from, $to) {
  for ($i = 0; ; $i++) {
    try { [IO.Directory]::Move($from, $to); return }
    catch { if ($i -ge 40) { throw }; Start-Sleep -Milliseconds 250 }
  }
}

$done = @()
try {
  foreach ($item in @(Get-ChildItem -Force -LiteralPath $Staged)) {
    $place = Join-Path $target $item.Name
    if (Test-Path -LiteralPath $place) {
      Move-Retry $place (Join-Path $backup $item.Name)
    }
    $done += $item.Name
    Move-Retry $item.FullName $place
  }
} catch {
  "$_" | Out-File -LiteralPath "$Download.log"
  foreach ($name in $done) {
    $place = Join-Path $target $name
    $old = Join-Path $backup $name
    if (Test-Path -LiteralPath $place) {
      Move-Retry $place (Join-Path $Staged $name)
    }
    if (Test-Path -LiteralPath $old) { Move-Retry $old $place }
  }
}
# Start-Process prendrait les crochets d'un chemin pour des jokers.
$info = New-Object Diagnostics.ProcessStartInfo $Exe
$info.WorkingDirectory = $target
[Diagnostics.Process]::Start($info) | Out-Null
Remove-Item -Recurse -Force -LiteralPath $work -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force -LiteralPath $Download -ErrorAction SilentlyContinue
''';

/// Lance le script de remplacement, qui survit à l'application.
Future<Process> startWindowsScript({
  required Directory staged,
  required File executable,
  required int waitFor,
  required Directory folder,
}) async {
  await folder.create(recursive: true);
  final script = File('${folder.path}/update.ps1');
  await script.writeAsString(_windowsScript, flush: true);
  final root = Platform.environment['SystemRoot'] ?? r'C:\Windows';
  String native(FileSystemEntity e) => e.absolute.path.replaceAll('/', r'\');
  return Process.start(
    '$root\\System32\\WindowsPowerShell\\v1.0\\powershell.exe',
    [
      '-NoProfile',
      '-NonInteractive',
      '-ExecutionPolicy',
      'Bypass',
      '-WindowStyle',
      'Hidden',
      '-File',
      native(script),
      '-Wait',
      '$waitFor',
      '-Staged',
      native(staged),
      '-Exe',
      native(executable),
      '-Download',
      native(folder),
    ],
    // Pas « detached » : PowerShell ne démarre pas sans console. Le script
    // continue de toute façon après la fermeture de l'application.
  );
}
