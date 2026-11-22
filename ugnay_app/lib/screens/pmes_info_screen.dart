import 'package:flutter/material.dart';

import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'pmes_login_screen.dart';
import 'pmes_seminars_screen.dart';

/// Explains the PMES application flow and links to the PMES login
/// and the upcoming seminar schedule.
class PmesInfoScreen extends StatelessWidget {
  const PmesInfoScreen({super.key});

  static const _steps = <(String, String)>[
    (
      'Create your account',
      'Register with your email and password, or use the account you already have.',
    ),
    (
      'Log in to the PMES portal',
      'Use the same email and password. No face scan is needed for PMES.',
    ),
    (
      'Pick a seminar schedule',
      'Choose an available Saturday schedule at PRIC Cooperative.',
    ),
    (
      'Complete the application',
      'Fill in your personal details, beneficiaries, education, and government IDs.',
    ),
    (
      'Draw your signature',
      'Sign inside the app; the signature is attached to your application.',
    ),
    (
      'Submit your application',
      'You will receive a PMES reference number once submitted.',
    ),
    (
      'Wait for review',
      'Admins review your application. If rejected, you can edit and resubmit it.',
    ),
    (
      'Attend the seminar',
      'Join your chosen PMES session on the scheduled Saturday.',
    ),
  ];

  void _openLogin(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PmesLoginScreen()),
    );
  }

  void _openSeminars(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PmesSeminarsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const FinAppBar(
              title: 'Apply for PMES',
              subtitle: 'Pre-Membership Education Seminar',
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  FinSpace.x16,
                  FinSpace.x8,
                  FinSpace.x16,
                  FinSpace.x24,
                ),
                children: [
                  Text(
                    'PMES is the required seminar for aspiring members of PRIC Cooperative.',
                    style: FinText.body.copyWith(color: FinColors.muted),
                  ),
                  const SizedBox(height: FinSpace.x4),
                  const Text(
                    'Saturdays only · PRIC Cooperative, Brgy. Pinagdanlayan, Dolores, Quezon',
                    style: FinText.meta,
                  ),
                  const SectionLabel('How to apply'),
                  for (var i = 0; i < _steps.length; i++) _step(i + 1, _steps[i]),
                  const SizedBox(height: FinSpace.x4),
                  Text(
                    'PMES approval is separate from account approval. It does not activate your account or change your membership type.',
                    style: FinText.meta.copyWith(height: 1.45),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            FinSpace.x16,
            FinSpace.x12,
            FinSpace.x16,
            FinSpace.x12,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: FinColors.border)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => _openLogin(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: FinColors.blue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(FinRadius.row),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Start application'),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => _openSeminars(context),
                  style: TextButton.styleFrom(
                    foregroundColor: FinColors.muted,
                    minimumSize: const Size.fromHeight(40),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('View seminar schedule'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _step(int number, (String, String) step) {
    final (title, body) = step;
    return Padding(
      padding: const EdgeInsets.only(bottom: FinSpace.x16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$number'.padLeft(2, '0'),
              style: FinText.label.copyWith(color: FinColors.faint),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: FinText.rowTitle.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: FinText.meta.copyWith(height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
