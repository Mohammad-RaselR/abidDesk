import 'package:flutter/foundation.dart';

import '../core/utils/validators.dart';
import '../models/app_entry.dart';
import '../models/link_record.dart';
import '../services/link_checker_service.dart';
import '../services/storage_service.dart';

/// State provider for monitoring Primary and Mirror download link health.
class LinkCheckerProvider extends ChangeNotifier {
  LinkCheckerProvider(this._storage, this._service) {
    reload();
  }

  final StorageService _storage;
  final LinkCheckerService _service;

  List<LinkRecord> _records = [];
  Map<String, AppEntry> _appsById = {};
  LinkStatus? _statusFilter;
  String _searchQuery = '';

  bool _isCheckingBatch = false;
  final Set<String> _checkingRecordIds = {};
  int _completedCount = 0;
  int _totalCheckCount = 0;
  String? _lastBannerError;

  List<LinkRecord> get allRecords => List.unmodifiable(_records);
  LinkStatus? get statusFilter => _statusFilter;
  String get searchQuery => _searchQuery;
  bool get isCheckingBatch => _isCheckingBatch;
  int get completedCount => _completedCount;
  int get totalCheckCount => _totalCheckCount;
  String? get lastBannerError => _lastBannerError;

  bool isCheckingRecord(String id) => _checkingRecordIds.contains(id);

  // Overview stats calculated strictly from stored records
  int get totalUrlsCount => _records.length;
  int get aliveCount =>
      _records.where((r) => r.status == LinkStatus.alive).length;
  int get brokenCount =>
      _records.where((r) => r.status == LinkStatus.broken).length;
  int get uncheckedCount =>
      _records.where((r) => r.status == LinkStatus.unchecked).length;
  int get restrictedOrUnknownCount =>
      _records.where((r) => r.status == LinkStatus.restrictedOrUnknown).length;

  AppEntry? appForRecord(LinkRecord record) => _appsById[record.appId];

  List<LinkRecord> get filteredRecords {
    final query = _searchQuery.trim().toLowerCase();
    return _records.where((record) {
      if (_statusFilter != null && record.status != _statusFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        final app = _appsById[record.appId];
        final haystack = [
          record.url,
          record.urlType.label,
          app?.appName ?? '',
          app?.packageName ?? '',
        ].join(' ').toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList();
  }

  void reload() {
    final apps = _storage.getAllApps();
    _appsById = {for (final a in apps) a.id: a};
    final raw = _storage.getAllLinkRecords()
      ..retainWhere((r) => _appsById.containsKey(r.appId));

    raw.sort((a, b) {
      // Prioritize Broken -> Unknown/Restricted -> Unchecked -> Alive
      final priorityA = _sortWeight(a.status);
      final priorityB = _sortWeight(b.status);
      if (priorityA != priorityB) return priorityA.compareTo(priorityB);
      final nameA = _appsById[a.appId]?.appName.toLowerCase() ?? '';
      final nameB = _appsById[b.appId]?.appName.toLowerCase() ?? '';
      final cmp = nameA.compareTo(nameB);
      if (cmp != 0) return cmp;
      return a.urlType.index.compareTo(b.urlType.index);
    });
    _records = raw;
    notifyListeners();
  }

  int _sortWeight(LinkStatus status) => switch (status) {
    LinkStatus.broken => 0,
    LinkStatus.restrictedOrUnknown => 1,
    LinkStatus.unchecked => 2,
    LinkStatus.alive => 3,
  };

  void setStatusFilter(LinkStatus? status) {
    _statusFilter = _statusFilter == status ? null : status;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void clearBannerError() {
    _lastBannerError = null;
    notifyListeners();
  }

  LinkRecord? getById(String id) {
    for (final r in _records) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// Checks all valid stored Primary & Mirror URLs concurrently within settings limit.
  Future<bool> checkAllLinks() async {
    if (_isCheckingBatch) return false;
    _lastBannerError = null;

    final validRecords = _records
        .where((r) => Validators.isValidHttpUrl(r.url))
        .toList();
    if (validRecords.isEmpty) return true;

    final settings = _storage.getSettings();
    _isCheckingBatch = true;
    _completedCount = 0;
    _totalCheckCount = validRecords.length;
    notifyListeners();

    try {
      await _service.checkBatch(
        validRecords,
        concurrencyLimit: settings.linkCheckConcurrency,
        timeoutSeconds: settings.linkCheckTimeoutSeconds,
        onProgress: (completed, total, updated) async {
          _completedCount = completed;
          _totalCheckCount = total;
          await _storage.saveLinkRecord(updated);
          final idx = _records.indexWhere((r) => r.id == updated.id);
          if (idx >= 0) {
            _records[idx] = updated;
          }
          notifyListeners();
        },
      );
      reload();
      return true;
    } on NoInternetConnectionException catch (e) {
      _lastBannerError = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _lastBannerError = 'Link check failed: $e';
      notifyListeners();
      return false;
    } finally {
      _isCheckingBatch = false;
      notifyListeners();
    }
  }

  /// Checks a single [LinkRecord] and persists the updated status locally.
  Future<LinkRecord?> checkSingleRecord(LinkRecord record) async {
    if (!Validators.isValidHttpUrl(record.url)) {
      _lastBannerError = 'URL "${record.url}" is not a valid HTTP/HTTPS URL.';
      notifyListeners();
      return null;
    }

    _lastBannerError = null;
    _checkingRecordIds.add(record.id);
    notifyListeners();

    final settings = _storage.getSettings();
    try {
      final outcome = await _service.checkSingleUrl(
        record.url,
        timeoutSeconds: settings.linkCheckTimeoutSeconds,
        verifyConnectivity: true,
      );
      final updated = LinkRecord(
        id: record.id,
        appId: record.appId,
        urlType: record.urlType,
        url: record.url,
        status: outcome.status,
        httpStatusCode: outcome.httpStatusCode,
        finalUrl: outcome.finalUrl,
        lastCheckedAt: outcome.checkedAt,
        errorMessage: outcome.errorMessage,
      );
      await _storage.saveLinkRecord(updated);
      reload();
      return updated;
    } on NoInternetConnectionException catch (e) {
      _lastBannerError = e.message;
      notifyListeners();
      return null;
    } catch (e) {
      _lastBannerError = 'Could not check URL: $e';
      notifyListeners();
      return null;
    } finally {
      _checkingRecordIds.remove(record.id);
      notifyListeners();
    }
  }

  /// Updates a link's URL in both [LinkRecord] and [AppEntry], marking it Unchecked.
  Future<void> editRecordUrl({
    required LinkRecord record,
    required String newUrl,
  }) async {
    await _storage.updateLinkUrlAndSyncApp(record: record, newUrl: newUrl);
    reload();
  }
}

