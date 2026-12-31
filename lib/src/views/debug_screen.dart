import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../review_kit.dart';
import '../models/review_statistics.dart';

/// A QA screen showing eligibility, counters and dates, with reset actions.
///
/// It brings its own theme and localizations, so it works when pushed from a
/// `material_ui` app or a legacy Flutter `MaterialApp`.
class ReviewDebugScreen extends StatefulWidget {
  /// Creates the debug screen.
  const ReviewDebugScreen({super.key});

  @override
  State<ReviewDebugScreen> createState() => _ReviewDebugScreenState();
}

class _ReviewDebugScreenState extends State<ReviewDebugScreen> {
  final _kit = ReviewKit.instance;
  ReviewStatistics? _stats;
  String? _eligibilityReason;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    if (!_kit.initialized) {
      setState(() {
        _stats = null;
        _eligibilityReason = 'ReviewKit not initialized';
      });
      return;
    }
    setState(() {
      _eligibilityReason = _kit.getEligibilityReason().toString();
      _stats = _kit.getStatistics();
    });
  }

  Future<void> _runAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {}
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final brightness =
        MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light;
    return Localizations.override(
      context: context,
      delegates: const [DefaultMaterialLocalizations.delegate],
      child: Theme(
        data: ThemeData(brightness: brightness),
        child: Builder(builder: _buildScreen),
      ),
    );
  }

  Widget _buildScreen(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ReviewKit Debug'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
        ],
      ),
      body: _stats == null
          ? Center(
              child: Text(
                _eligibilityReason ?? 'Loading...',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildEligibilityCard(context),
                const SizedBox(height: 16),
                _buildCountersCard(context),
                const SizedBox(height: 16),
                _buildEventsCard(context),
                const SizedBox(height: 16),
                _buildDatesCard(context),
                const SizedBox(height: 16),
                _buildActionsCard(context),
              ],
            ),
    );
  }

  Widget _buildEligibilityCard(BuildContext context) {
    final isEligible = _kit.lastEligibility?.eligible ?? _stats!.isEligible;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Eligibility Status',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  isEligible ? Icons.check_circle : Icons.cancel,
                  color: isEligible ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 8),
                Text(
                  isEligible ? 'Eligible' : 'Not Eligible',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isEligible ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),
            if (_kit.lastReason != null) ...[
              const SizedBox(height: 12),
              Text(
                'Reason: ${_kit.lastReason!.summary}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_kit.lastReason!.details.isNotEmpty) ...[
                const SizedBox(height: 4),
                ..._kit.lastReason!.details.map(
                  (d) => Text('  • $d', style: const TextStyle(fontSize: 12)),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCountersCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Counters', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _buildStatRow('Launches', '${_stats!.launchCount}'),
            _buildStatRow(
              'Usage Time',
              '${(_stats!.usageDurationSeconds / 60).round()}m',
            ),
            _buildStatRow('Cooldown', _cooldownLabel()),
          ],
        ),
      ),
    );
  }

  String _cooldownLabel() {
    if (!_stats!.cooldownActive) return 'None';
    final days = _stats!.cooldownRemainingDays;
    return days == null
        ? 'Active until restart'
        : 'Active (${days}d remaining)';
  }

  Widget _buildEventsCard(BuildContext context) {
    final events = _stats!.eventTotals;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Custom Events',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (events.isEmpty)
              const Text(
                'No events recorded',
                style: TextStyle(color: Colors.grey),
              )
            else
              ...events.entries.map((e) => _buildStatRow(e.key, '${e.value}')),
          ],
        ),
      ),
    );
  }

  Widget _buildDatesCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dates', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _buildStatRow('Install Date', _fmtDate(_stats!.installDate)),
            _buildStatRow('First Launch', _fmtDate(_stats!.firstLaunchDate)),
            _buildStatRow(
              'Last Review Request',
              _fmtDate(_stats!.lastReviewRequestDate),
            ),
            _buildStatRow(
              'Last Store Redirect',
              _fmtDate(_stats!.lastStoreRedirectDate),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionsCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Actions', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  label: const Text('Reset All'),
                  onPressed: () => unawaited(_runAction(_kit.resetAll)),
                ),
                ActionChip(
                  label: const Text('Reset Launches'),
                  onPressed: () => unawaited(_runAction(_kit.resetLaunches)),
                ),
                ActionChip(
                  label: const Text('Reset Events'),
                  onPressed: () => unawaited(_runAction(_kit.resetEvents)),
                ),
                ActionChip(
                  label: const Text('Reset Cooldowns'),
                  onPressed: () => unawaited(_runAction(_kit.resetCooldowns)),
                ),
                ActionChip(
                  label: const Text('Never ask again'),
                  onPressed: () =>
                      unawaited(_runAction(ReviewKit.declineForever)),
                ),
                ActionChip(
                  label: const Text('Allow asking again'),
                  onPressed: () =>
                      unawaited(_runAction(ReviewKit.allowAskingAgain)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  String _fmtDate(DateTime? date) {
    if (date == null) return 'N/A';
    return '${date.year}-${_pad(date.month)}-${_pad(date.day)}';
  }

  String _pad(int n) => n.toString().padLeft(2, '0');
}
