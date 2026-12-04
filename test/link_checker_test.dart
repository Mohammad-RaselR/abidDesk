import 'dart:io';

import 'package:abid_desk/models/app_category.dart';
import 'package:abid_desk/models/link_record.dart';
import 'package:abid_desk/providers/catalog_provider.dart';
import 'package:abid_desk/providers/link_checker_provider.dart';
import 'package:abid_desk/services/link_checker_service.dart';
import 'package:abid_desk/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;
  late StorageService storage;
  late HttpServer server;
  late int port;
  var headGetsBytes = 0;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('abiddesk_link_test_');
    storage = StorageService();
    await storage.init(overrideDirectoryPath: tempDir.path);
    headGetsBytes = 0;

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    port = server.port;
    server.listen((req) async {
      final path = req.uri.path;
      if (path == '/ok.apk') {
        req.response.statusCode = 200;
        await req.response.close();
        return;
      }
      if (path == '/missing.apk') {
        req.response.statusCode = 404;
        await req.response.close();
        return;
      }
      if (path == '/expired.apk') {
        req.response.statusCode = 410;
        await req.response.close();
        return;
      }
      if (path == '/redirect') {
        req.response.statusCode = 302;
        req.response.headers.set('location', 'http://127.0.0.1:$port/final.apk');
        await req.response.close();
        return;
      }
      if (path == '/final.apk') {
        req.response.statusCode = 200;
        await req.response.close();
        return;
      }
      if (path == '/no-head.apk') {
        if (req.method == 'HEAD') {
          req.response.statusCode = 405;
          await req.response.close();
          return;
        }
        // Simulate large APK download on GET if client didn't limit/cancel
        req.response.statusCode = 206;
        req.response.headers.set('content-range', 'bytes 0-0/1048576');
        final payload = List<int>.filled(64, 0x41);
        headGetsBytes += payload.length;
        req.response.add(payload);
        await req.response.close();
        return;
      }
      if (path == '/restricted.apk') {
        req.response.statusCode = 403;
        await req.response.close();
        return;
      }
      if (path == '/slow.apk') {
        await Future<void>.delayed(const Duration(seconds: 5));
        req.response.statusCode = 200;
        await req.response.close();
        return;
      }
      req.response.statusCode = 502;
      await req.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await storage.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('classifies 200, 404, 410, 302 redirect, 405 HEAD->GET, 403 restricted, and timeouts accurately', () async {
    final service = LinkCheckerService(connectivityCheck: () async => true);

    final ok = await service.checkSingleUrl(
      'http://127.0.0.1:$port/ok.apk',
      timeoutSeconds: 3,
    );
    expect(ok.status, LinkStatus.alive);
    expect(ok.httpStatusCode, 200);

    final broken404 = await service.checkSingleUrl(
      'http://127.0.0.1:$port/missing.apk',
      timeoutSeconds: 3,
    );
    expect(broken404.status, LinkStatus.broken);
    expect(broken404.httpStatusCode, 404);

    final broken410 = await service.checkSingleUrl(
      'http://127.0.0.1:$port/expired.apk',
      timeoutSeconds: 3,
    );
    expect(broken410.status, LinkStatus.broken);
    expect(broken410.httpStatusCode, 410);

    final redirected = await service.checkSingleUrl(
      'http://127.0.0.1:$port/redirect',
      timeoutSeconds: 3,
    );
    expect(redirected.status, LinkStatus.alive);
    expect(redirected.finalUrl, 'http://127.0.0.1:$port/final.apk');

    final noHead = await service.checkSingleUrl(
      'http://127.0.0.1:$port/no-head.apk',
      timeoutSeconds: 3,
    );
    expect(noHead.status, LinkStatus.alive);
    expect(noHead.httpStatusCode, 206);
    expect(headGetsBytes, greaterThan(0));

    final restricted = await service.checkSingleUrl(
      'http://127.0.0.1:$port/restricted.apk',
      timeoutSeconds: 3,
    );
    expect(restricted.status, LinkStatus.restrictedOrUnknown);
    expect(restricted.httpStatusCode, 403);

    final timedOut = await service.checkSingleUrl(
      'http://127.0.0.1:$port/slow.apk',
      timeoutSeconds: 1,
    );
    expect(timedOut.status, LinkStatus.restrictedOrUnknown);
  });

  test('preserves link statuses when offline and resets to Unchecked when URL edited', () async {
    final catalog = CatalogProvider(storage);
    final app = await catalog.addApp(
      appName: 'LinkTestApp',
      packageName: 'site.abidstore.linktest',
      versionName: '1.0.0',
      fileSizeMb: 5.0,
      category: AppCategory.tool,
      primaryDownloadUrl: 'http://127.0.0.1:$port/ok.apk',
      backupMirrorUrl: 'http://127.0.0.1:$port/missing.apk',
      isPublished: true,
    );

    final onlineService = LinkCheckerService(connectivityCheck: () async => true);
    final onlineProvider = LinkCheckerProvider(storage, onlineService);

    expect(onlineProvider.totalUrlsCount, 2);
    expect(onlineProvider.uncheckedCount, 2);

    final checkedOk = await onlineProvider.checkAllLinks();
    expect(checkedOk, isTrue);
    expect(onlineProvider.aliveCount, 1);
    expect(onlineProvider.brokenCount, 1);

    // Offline attempt must return false and preserve existing Alive/Broken statuses
    final offlineService = LinkCheckerService(
      connectivityCheck: () async => false,
    );
    final offlineProvider = LinkCheckerProvider(storage, offlineService);
    final offlineResult = await offlineProvider.checkAllLinks();
    expect(offlineResult, isFalse);
    expect(offlineProvider.lastBannerError, isNotNull);
    expect(offlineProvider.aliveCount, 1);
    expect(offlineProvider.brokenCount, 1);

    // Editing broken URL resets it to Unchecked and rechecking updates it to Alive
    final brokenRecord = offlineProvider.allRecords.firstWhere(
      (r) => r.appId == app.id && r.urlType == LinkType.mirror,
    );
    await onlineProvider.editRecordUrl(
      record: brokenRecord,
      newUrl: 'http://127.0.0.1:$port/ok.apk',
    );
    final editedRecord = onlineProvider.getById(brokenRecord.id)!;
    expect(editedRecord.status, LinkStatus.unchecked);
    expect(
      storage.getAppById(app.id)?.backupMirrorUrl,
      'http://127.0.0.1:$port/ok.apk',
    );

    final rechecked = await onlineProvider.checkSingleRecord(editedRecord);
    expect(rechecked?.status, LinkStatus.alive);
  });
}

