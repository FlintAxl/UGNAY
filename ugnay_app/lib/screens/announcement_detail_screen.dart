import 'package:flutter/material.dart';

import '../announcement_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

class AnnouncementDetailScreen extends StatelessWidget {
  final Announcement announcement;

  const AnnouncementDetailScreen({super.key, required this.announcement});

  @override
  Widget build(BuildContext context) {
    final expiresAt = announcement.expiresAt;
    final hasExpiry = expiresAt != null && expiresAt.isNotEmpty;

    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const FinAppBar(title: 'Announcement'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  FinSpace.x16,
                  FinSpace.x12,
                  FinSpace.x16,
                  FinSpace.x24,
                ),
                children: [
                  Container(
                    padding: const EdgeInsets.all(FinSpace.x20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(FinRadius.group),
                      border: Border.all(color: FinColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: FinColors.blueSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.campaign_outlined,
                                size: 20,
                                color: FinColors.blue,
                              ),
                            ),
                            const SizedBox(width: FinSpace.x12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Posted ${formatDisplayDate(announcement.createdAt)}',
                                    style: FinText.meta,
                                  ),
                                  if (announcement.createdByName.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'By ${announcement.createdByName}',
                                      style: FinText.meta,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: FinSpace.x16),
                        Text(
                          announcement.title,
                          style: FinText.title.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (hasExpiry) ...[
                          const SizedBox(height: FinSpace.x8),
                          StatusPill(
                            'Until ${formatDisplayDate(expiresAt)}',
                            tone: StatusTone.info,
                          ),
                        ],
                        const SizedBox(height: FinSpace.x16),
                        const Hairline(),
                        const SizedBox(height: FinSpace.x16),
                        SelectableText(
                          announcement.body,
                          style: FinText.body.copyWith(height: 1.55),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
