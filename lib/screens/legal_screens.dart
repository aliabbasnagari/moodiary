import 'package:flutter/material.dart';

class _LegalBlock {
  const _LegalBlock(this.heading, this.paragraphs);

  final String heading;
  final List<String> paragraphs;
}

/// Shared chrome for the legal documents: scrollable, readable, copyable.
class _LegalScaffold extends StatelessWidget {
  const _LegalScaffold({required this.title, required this.sections});

  final String title;
  final List<_LegalBlock> sections;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700),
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
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              children: [
                for (final section in sections)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          section.heading,
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        for (final paragraph in section.paragraphs)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: SelectableText(
                              paragraph,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(height: 1.5),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const String _contact =
    'Questions: aliabbasnagari@users.noreply.github.com';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _LegalScaffold(
      title: 'Privacy Policy',
      sections: const [
        _LegalBlock('The short version', [
          'Effective: December 14, 2026',
          'Moodiary is built local-first: your mood entries, notes, and '
              'settings live on your device. Moodiary does not sell your '
              'data, shows no ads, and requires no account.',
        ]),
        _LegalBlock('What we store', [
          'All of the following is stored locally on your device using the '
              'operating system\'s preference storage:',
          '• Mood entries — mood, notes, prompt responses, trigger tags, timestamps\n'
              '• Logging goals, streaks, and achievements\n'
              '• Reminder settings (time of day, on/off)\n'
              '• Forecast snapshots and app preferences (theme, onboarding state)',
          'JSON backups are created only when you explicitly export them, and '
              'are shared through the system share sheet to a destination you '
              'choose.',
        ]),
        _LegalBlock('Data we collect', [
          'Moodiary does not collect, transmit, or sell personal data. There '
              'are no analytics or advertising SDKs, and no account is '
              'required.',
          'When a build ships with crash reporting enabled (via Sentry), '
              'crash dumps may include technical device details — OS version, '
              'app version, device model. Crash reports never include your '
              'mood entries, notes, or any identifier tied to you, and crash '
              'reporting can be declined where your platform requires it.',
          'If future versions add optional cloud sync, this policy will be '
              'updated before that feature ships, and sync will be opt-in.',
        ]),
        _LegalBlock('Third parties', [
          'Exports use the platform share sheet: your data leaves the device '
              'only when you explicitly share it. Crisis helpline links open '
              'your phone app or browser through the operating system.',
        ]),
        _LegalBlock('Health information', [
          'Moodiary is a self-care tracking tool, not a medical device. It '
              'does not diagnose, treat, or prevent any condition.',
        ]),
        _LegalBlock('Children', [
          'Moodiary is not directed to children under 13 and does not '
              'knowingly collect data from them.',
        ]),
        _LegalBlock('Your control', [
          'Deleting the app removes all locally stored data. You can export a '
              'backup at any time; restoring replaces the entries on this '
              'device.',
        ]),
        _LegalBlock('Changes', [
          'Material changes will be reflected here with a new effective date.',
        ]),
        _LegalBlock('Contact', [_contact]),
      ],
    );
  }
}

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _LegalScaffold(
      title: 'Terms of Service',
      sections: const [
        _LegalBlock('Using Moodiary', [
          'Effective: December 14, 2026',
          'Moodiary is a mood-tracking and self-reflection tool provided by '
              'aliabbasnagari ("we", "us"). By using the app you agree to '
              'these terms.',
        ]),
        _LegalBlock('Not medical advice', [
          'Moodiary is not a medical device and does not provide medical '
              'advice, diagnosis, or treatment. Always seek the advice of a '
              'qualified health provider with any questions you may have '
              'about a condition. Never disregard professional advice because '
              'of something in the app.',
          'If you are in crisis, use the in-app "Need help now?" resources or '
              'contact your local emergency services.',
        ]),
        _LegalBlock('Your content', [
          'You own your entries. The app stores them on your device; you are '
              'responsible for any backups you create and keep.',
        ]),
        _LegalBlock('Acceptable use', [
          'Do not misuse the app or attempt to disrupt it. Moodiary currently '
              'hosts no user-generated content and shares nothing publicly.',
        ]),
        _LegalBlock('Subscriptions', [
          'Future versions may offer optional paid features. Paid features '
              'will be clearly labeled and priced, and recurring purchases '
              'can be canceled at any time through your app store; refunds are '
              'handled under that store\'s rules.',
        ]),
        _LegalBlock('Warranty & liability', [
          'The app is provided "as is" without warranties of any kind. To the '
              'maximum extent permitted by law, we are not liable for damages '
              'arising from use of the app. Moodiary is not a substitute for '
              'professional care.',
        ]),
        _LegalBlock('Changes', [
          'We may update these terms; continued use of Moodiary after changes '
              'means you accept them.',
        ]),
        _LegalBlock('Contact', [_contact]),
      ],
    );
  }
}