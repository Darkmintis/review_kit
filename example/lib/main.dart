import 'package:material_ui/material_ui.dart';
import 'package:review_kit/review_kit.dart';

const _taskEvent = 'task_completed';
const _taskEventNeed = 2;
const _minLaunches = 1;
const _cooldown = Duration(days: 7);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await ReviewKit.init(
    config: ReviewConfig(
      minLaunches: _minLaunches,
      cooldown: _cooldown,
      onePerSession: true,
      events: const {_taskEvent: _taskEventNeed},
      debug: true,
    ),
    appVersion: '1.0.0',
  );

  runApp(const ReviewKitExample());
}

class ReviewKitExample extends StatelessWidget {
  const ReviewKitExample({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ReviewKit example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const ReviewDemo(),
    );
  }
}

class ReviewDemo extends StatelessWidget {
  const ReviewDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ReviewKit.instance,
      builder: (context, _) {
        final kit = ReviewKit.instance;
        final stats = kit.getStatistics();
        final eventCount = stats.eventTotals[_taskEvent] ?? 0;
        final launchesOk = stats.launchCount >= _minLaunches;
        final eventOk = eventCount >= _taskEventNeed;
        final cooldownOk = !stats.cooldownActive;

        return Scaffold(
          appBar: AppBar(
            title: const Text('ReviewKit'),
            actions: [
              IconButton(
                icon: const Icon(Icons.bug_report_outlined),
                tooltip: 'Debug screen',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ReviewDebugScreen()),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Live demo of the rules this app configured. '
                'Complete the task twice, then request a review. '
                'Unset conditions are not checked.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              _StatusBanner(eligible: stats.isEligible),
              const SizedBox(height: 8),
              Text(
                // Refreshed by getStatistics() above.
                kit.lastEligibility?.reasons.join('\n') ?? '',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              _RuleCard(
                title: 'minLaunches: $_minLaunches',
                how:
                    'Counted automatically each time the app starts. '
                    'This process already counts as 1.',
                progress: '${stats.launchCount} / $_minLaunches',
                passing: launchesOk,
              ),
              const SizedBox(height: 8),
              _RuleCard(
                title: 'events: $_taskEvent x $_taskEventNeed',
                how:
                    'Call ReviewKit.track after a real success '
                    '(purchase, level complete). Tap Complete task below.',
                progress: '$eventCount / $_taskEventNeed',
                passing: eventOk,
              ),
              const SizedBox(height: 8),
              _RuleCard(
                title: 'cooldown: ${_cooldown.inDays} days',
                how:
                    'After a prompt, wait before asking again so you do not '
                    'burn the store quota.',
                progress: stats.cooldownActive
                    ? (stats.cooldownRemainingDays != null
                          ? '${stats.cooldownRemainingDays}d remaining'
                          : 'Already asked this run')
                    : 'No recent prompt',
                passing: cooldownOk,
              ),
              const SizedBox(height: 8),
              const _RuleCard(
                title: 'onePerSession: true',
                how:
                    'At most one native prompt until the user kills the app. '
                    'This is not a second launch counter.',
                progress: 'Enforced after Request review',
                passing: true,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () async {
                  await ReviewKit.track(_taskEvent);
                },
                icon: const Icon(Icons.check),
                label: const Text('Complete task'),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: () => _requestReview(context),
                icon: const Icon(Icons.star_outline),
                label: const Text('Request review'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _openStore(context),
                icon: const Icon(Icons.storefront_outlined),
                label: const Text('Rate us (store listing)'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: ReviewKit.declineForever,
                icon: const Icon(Icons.block),
                label: const Text('Never ask again'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () async {
                  await ReviewKit.instance.resetEvents();
                  await ReviewKit.instance.resetCooldowns();
                  await ReviewKit.allowAskingAgain();
                },
                child: const Text('Reset demo'),
              ),
              const SizedBox(height: 16),
              Text(
                'requestReview() returning true means the OS API was called. '
                'Google Play and the App Store may still hide the dialog. '
                'That is normal on many emulators.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openStore(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    // Android needs no id. Pass your own App Store id on iOS.
    final opened = await ReviewKit.openStoreListing();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          opened ? 'Store listing opened.' : 'Could not open the store.',
        ),
      ),
    );
  }

  Future<void> _requestReview(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final kit = ReviewKit.instance;
    final eligible = kit.checkEligibility().eligible;
    final requested = await ReviewKit.requestReview();

    final String message;
    if (requested) {
      message = 'Native review API was called.';
    } else if (!eligible) {
      message = 'Blocked by a rule. See the list above.';
    } else {
      message = 'Rules passed, but this device has no review dialog. Common on emulators.';
    }

    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.eligible});

  final bool eligible;

  @override
  Widget build(BuildContext context) {
    final color = eligible
        ? Theme.of(context).colorScheme.primaryContainer
        : Theme.of(context).colorScheme.errorContainer;
    final onColor = eligible
        ? Theme.of(context).colorScheme.onPrimaryContainer
        : Theme.of(context).colorScheme.onErrorContainer;

    return Material(
      color: color,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          eligible
              ? 'Eligible. Request review will call the native API.'
              : 'Not eligible yet. Finish the red rules, then request.',
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: onColor),
        ),
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({
    required this.title,
    required this.how,
    required this.progress,
    required this.passing,
  });

  final String title;
  final String how;
  final String progress;
  final bool passing;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  passing ? Icons.check_circle : Icons.cancel,
                  color: passing
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Text(progress, style: Theme.of(context).textTheme.labelLarge),
              ],
            ),
            const SizedBox(height: 8),
            Text(how, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
