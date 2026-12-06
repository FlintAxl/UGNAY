import 'package:flutter/material.dart';

import '../ui/tokens.dart';
import '../ui/widgets.dart';

class AboutCoopScreen extends StatelessWidget {
  const AboutCoopScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinColors.page,
      body: Column(
        children: [
          const FinAppBar(
            title: 'About PRIC',
            subtitle: 'Cooperative profile & service guide',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                FinSpace.x16,
                FinSpace.x16,
                FinSpace.x16,
                FinSpace.x24,
              ),
              children: [
                Container(
                  padding: const EdgeInsets.all(FinSpace.x20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: FinColors.gradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PRIC MPC (2000)',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Pantay Rural Improvement Club Multipurpose Cooperative',
                        style: TextStyle(fontSize: 13, color: Colors.white70),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Barangay Pinagdanlayan, Dolores, Quezon',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SectionLabel('Registration & Contact'),
                ListGroup(
                  children: [
                    _infoRow(
                      Icons.verified_outlined,
                      'CDA Registration',
                      '9520-04002265',
                    ),
                    _infoRow(
                      Icons.receipt_outlined,
                      'TIN',
                      '005-343-410-000',
                    ),
                    _infoRow(
                      Icons.phone_outlined,
                      'Telephone / Mobile',
                      '(042) 565-6933 / 0919-009-1240',
                    ),
                    _infoRow(
                      Icons.language_outlined,
                      'Website',
                      'www.hillside-pricmpc.com',
                    ),
                    _infoRow(
                      Icons.location_on_outlined,
                      'Office Address',
                      'Barangay Pinagdanlayan, Dolores, Quezon',
                    ),
                  ],
                ),
                const SectionLabel('Cooperative Service Guide'),
                ListGroup(
                  children: [
                    _guideRow(
                      'Weekly Contributions (Fully Pledged)',
                      'Members pay ₱100.00 to ₱300.00 once per week (Mon–Sun). Cashier-audited payments split 20% Share Capital, 30% Savings, and 50% United Tulong with a digital receipt.',
                    ),
                    _guideRow(
                      'PMES & Membership',
                      'Pre-Membership Education Seminars are held on scheduled Saturdays at PRIC Cooperative. Associate members may upgrade to Fully Pledged upon completion.',
                    ),
                    _guideRow(
                      'Equipment & Event Rentals',
                      'Standard rental duration is 3 days with a 50% down payment at pick-up and 1% daily late penalty thereafter. Releases and returns are closed on weekends.',
                    ),
                    _guideRow(
                      'Ginger Bidding',
                      'Check open buying rounds and farmgate pricing updates posted by the cooperative production desk.',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return ListRow(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: FinColors.blue),
          const SizedBox(width: FinSpace.x12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: FinText.meta),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: FinText.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _guideRow(String title, String body) {
    return ListRow(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: FinText.rowTitle),
          const SizedBox(height: 4),
          Text(body, style: FinText.meta),
        ],
      ),
    );
  }
}
