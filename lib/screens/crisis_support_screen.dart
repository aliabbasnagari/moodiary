import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/app_card.dart';

/// One tappable way to reach a crisis resource (call, text, or website).
class CrisisAction {
  const CrisisAction(this.label, this.uri, {this.isExternal = false});

  final String label;
  final String uri;
  final bool isExternal;
}

/// A named helpline or support resource with its actions.
class CrisisResource {
  const CrisisResource(this.name, this.description, this.actions);

  final String name;
  final String description;
  final List<CrisisAction> actions;
}

const List<CrisisResource> crisisResources = <CrisisResource>[
  CrisisResource(
    'In an emergency',
    'If you or someone near you is in immediate danger, call your local '
        'emergency number.',
    [
      CrisisAction('Call 911', 'tel:911'),
      CrisisAction('Call 112', 'tel:112'),
    ],
  ),
  CrisisResource(
    '988 Suicide & Crisis Lifeline (US)',
    'Free, confidential support 24/7 for anyone in the US facing a mental '
        'health crisis — call or text.',
    [
      CrisisAction('Call 988', 'tel:988'),
      CrisisAction('Text 988', 'sms:988'),
    ],
  ),
  CrisisResource(
    'Crisis Text Line',
    'Free 24/7 counseling by text in the US, UK, and Canada.',
    [
      CrisisAction('Text HOME to 741741', 'sms:741741'),
    ],
  ),
  CrisisResource(
    'Samaritans (UK & ROI)',
    'Emotional support line, 24/7, free from any phone.',
    [
      CrisisAction('Call 116 123', 'tel:116123'),
    ],
  ),
  CrisisResource(
    'Findahelpline',
    'An international directory of helplines in every country.',
    [
      CrisisAction(
        'Open findahelpline.com',
        'https://findahelpline.com',
        isExternal: true,
      ),
    ],
  ),
];

/// Launches [action]; shows a snackbar when the device cannot handle it.
Future<void> launchCrisisAction(
    BuildContext context, CrisisAction action) async {
  final messenger = ScaffoldMessenger.of(context);
  var launched = false;
  try {
    launched = await launchUrl(
      Uri.parse(action.uri),
      mode: action.isExternal
          ? LaunchMode.externalApplication
          : LaunchMode.platformDefault,
    );
  } catch (_) {
    // No handler on this platform — report below.
  }
  if (!launched && context.mounted) {
    messenger.showSnackBar(
      SnackBar(
        content: Text('Couldn\'t open ${action.label} on this device.'),
      ),
    );
  }
}

/// Always-available crisis help: helplines, text lines, and an emergency
/// pointer. Never gated, never paywalled (see PHASES.md safety invariant).
class CrisisSupportScreen extends StatelessWidget {
  const CrisisSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Need help now?',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'If you are in immediate danger, contact your local '
                    'emergency services. The resources below are free, '
                    'confidential, and available 24/7.',
                    style: TextStyle(color: context.onSurface),
                  ),
                ),
                const SizedBox(height: 16),
                for (final resource in crisisResources) ...[
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          resource.name,
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          resource.description,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: context.onSurfaceMuted),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final action in resource.actions)
                              ActionChip(
                                label: Text(action.label),
                                onPressed: () =>
                                    launchCrisisAction(context, action),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'Moodiary is a self-care tracking tool, not a medical '
                    'device. It does not provide diagnosis or treatment. '
                    'Trained counselors are ready to listen right now — '
                    'please reach out.',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: context.onSurfaceMuted),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}